.pragma library
.import "CommandParser.js" as CommandParser

// The launcher's query modes: which one a query is in, and the result rows of the modes that
// build their own (everything but app/file search and the wallpaper/clipboard selectors).
// Pure functions; what comes from QML (the calculation, the search URL, the monitor) is passed
// in. A new mode is a case in classify() plus, when it lists rows, a builder here.

// { mode, terms }: mode is empty, resolution, command, web, files, github, wallpaper,
// clipboard, calculator or search (apps only: files and folders need the "/" prefix); terms is the query without its prefix. calculation is
// Calculator.tryCalculate(query) (null when the query isn't a calculation)
function classify(query, calculation) {
    const text = String(query || "").trim();
    if (text.length === 0)
        return { mode: "empty", terms: "" };
    if (/^res(?:\s|$)/i.test(text))
        return { mode: "resolution", terms: text.replace(/^res\s*/i, "") };
    if (text.startsWith(">"))
        return { mode: "command", terms: text.slice(1).trim() };
    if (text.startsWith("?"))
        return { mode: "web", terms: text.slice(1).trim() };
    if (text.startsWith("/"))
        return { mode: "files", terms: text.slice(1).trim() };
    if (/^github\s+/i.test(text))
        return { mode: "github", terms: text.replace(/^github\s+/i, "").trim() };
    if (/^wall(?:\s|$)/i.test(text))
        return { mode: "wallpaper", terms: text.replace(/^wall\s*/i, "").trim() };
    if (/^clip(?:\s|$)/i.test(text))
        return { mode: "clipboard", terms: text.replace(/^clip\s*/i, "").trim() };
    if (calculation !== null && calculation !== undefined)
        return { mode: "calculator", terms: text };
    return { mode: "search", terms: text };
}

// the modes the launcher hands to a selector instead of its list
function isSelector(mode) {
    return mode === "wallpaper" || mode === "clipboard";
}

// ">": the one line typed, run directly or in the terminal
function commandResults(terms, terminalLabel) {
    const parsed = CommandParser.parseCommandLine(terms);
    return [{
        type: "command",
        id: "command:current",
        name: parsed.valid ? parsed.args.join(" ") : "Run command in " + terminalLabel,
        icon: "utilities-terminal",
        details: parsed.valid
            ? (CommandParser.commandRunsDirectly(parsed.args) ? "System action" : "Runs in " + terminalLabel)
            : (terms.length === 0
                ? "Type a command after >"
                : parsed.error),
        commandArgs: parsed.valid ? parsed.args : [],
        valid: parsed.valid
    }];
}

// "?": url is the search URL for terms (launcher.searchUrl)
function webResults(terms, url) {
    if (terms.length === 0)
        return [];
    return [{
        type: "web",
        id: "web:" + terms,
        name: terms,
        icon: "web-browser",
        details: "Web search",
        url: url
    }];
}

function githubResults(terms) {
    return [{
        type: "web",
        id: "github:" + terms,
        name: terms,
        icon: "github",
        details: "GitHub search",
        url: "https://github.com/search?q=" + encodeURIComponent(terms)
    }];
}

// formatted: Calculator.formatNumber of the result, or null when there's none
function calculatorResults(query, formatted) {
    if (formatted === null)
        return [];
    return [{
        type: "calculator",
        id: "calculator:" + query,
        name: formatted,
        icon: "accessories-calculator",
        details: "Enter copies the result",
        result: formatted
    }];
}

// "res": info is the focused monitor's lastIpcObject (Hyprland's JSON for it)
function resolutionResults(info, terms) {
    if (!info || !info.name || !info.availableModes)
        return [];

    const current = info.width + "x" + info.height + "@" + Math.round(info.refreshRate);
    const modes = ({});
    const addMode = function(width, height, refresh) {
        const key = width + "x" + height + "@" + Math.round(refresh);
        if (!modes[key] || refresh > modes[key].refresh)
            modes[key] = { key: key, width: width, height: height, refresh: refresh };
    };
    addMode(info.width, info.height, info.refreshRate);
    for (let i = 0; i < info.availableModes.length; i++) {
        const match = String(info.availableModes[i]).match(/^(\d+)x(\d+)@([\d.]+)Hz$/);
        if (match)
            addMode(Number(match[1]), Number(match[2]), Number(match[3]));
    }

    const results = Object.values(modes).sort(function(first, second) {
        return second.width * second.height - first.width * first.height
            || second.refresh - first.refresh;
    }).map(function(mode) {
        const label = mode.width + "x" + mode.height + " · " + Math.round(mode.refresh) + " Hz";
        return {
            type: "resolution",
            id: "resolution:" + mode.key,
            name: label,
            icon: "video-display",
            details: info.name + (mode.key === current ? " · Current" : ""),
            commandArgs: [info.name, mode.width + "x" + mode.height + "@" + mode.refresh.toFixed(2), String(info.scale)]
        };
    });
    results.unshift({
        type: "resolution",
        id: "resolution:default",
        name: "Default resolution",
        icon: "video-display",
        details: "All monitors",
        commandArgs: []
    });

    const words = terms.toLowerCase().split(/\s+/);
    return results.filter(function(item) {
        return words.every(function(word) { return item.name.toLowerCase().includes(word); });
    });
}

// the shell's own settings app, for "settings", "shell", "preferences"…; null otherwise
function settingsShortcut(query) {
    const lower = String(query || "").toLowerCase();
    const wanted = lower.length >= 3
        && ["shell settings", "settings", "preferences", "quickshell"].some(function(word) {
            return word.startsWith(lower);
        });
    return wanted ? {
        type: "settings",
        id: "shell:settings",
        name: "Shell settings",
        icon: "preferences-system",
        details: "Bar, launcher, notifications, weather…"
    } : null;
}
