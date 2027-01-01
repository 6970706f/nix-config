.pragma library
.import "CommandParser.js" as CommandParser

// The launcher's query modes: which one a query is in, and the result rows of the modes that
// build their own (everything but app/file search).
// Pure functions; what comes from QML (the calculation, the search URL) is passed in. A new mode
// is a case in classify() plus, when it lists rows, a builder here.

// { mode, terms }: mode is empty, all (only a space typed), command, web, files, github,
// calculator or search (apps and actions: files and folders need the "/" prefix);
// terms is the query without its prefix. calculation is Calculator.tryCalculate(query) (null when
// the query isn't a calculation)
function classify(query, calculation) {
    const text = String(query || "").trim();
    if (text.length === 0)
        return { mode: String(query || "").length > 0 ? "all" : "empty", terms: "" };
    if (text.startsWith(">"))
        return { mode: "command", terms: text.slice(1).trim() };
    if (text.startsWith("?"))
        return { mode: "web", terms: text.slice(1).trim() };
    if (text.startsWith("/"))
        return { mode: "files", terms: text.slice(1).trim() };
    if (/^github\s+/i.test(text))
        return { mode: "github", terms: text.replace(/^github\s+/i, "").trim() };
    if (calculation !== null && calculation !== undefined)
        return { mode: "calculator", terms: text };
    return { mode: "search", terms: text };
}

// ">": the one line typed, run directly or in the terminal
function commandResults(terms, terminalLabel) {
    const parsed = CommandParser.parseCommandLine(terms);
    return [{
        type: "command",
        id: "command:current",
        name: parsed.valid ? parsed.args.join(" ") : "Run command in " + terminalLabel,
        glyph: "terminal",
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
        glyph: "web",
        details: "Web search",
        url: url
    }];
}

function githubResults(terms) {
    return [{
        type: "web",
        id: "github:" + terms,
        name: terms,
        glyph: "code",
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
        glyph: "calculator",
        details: "Enter copies the result",
        result: formatted
    }];
}

// What the shell itself can do, found by name or keywords next to the applications. `words` puts
// one first when it's typed, whatever else matches; `session` are the entries of services/Session.
function actions(session) {
    return [
        { key: "settings", name: "Shell settings", glyph: "settings", keywords: "preferences options quickshell",
          words: ["settings", "preferences", "quickshell"] },
        { key: "theme", name: "Switch light and dark theme", glyph: "appearance", keywords: "mode appearance black white" },
        { key: "wallpaper", name: "Wallpaper", glyph: "wallpaper", keywords: "background picture", words: ["wall"] },
        { key: "displays", name: "Display resolution", glyph: "monitor", keywords: "monitor screen scale refresh rate" },
        { key: "network", name: "Internet", glyph: "wifi4", keywords: "network wifi cable ethernet" },
        { key: "sound", name: "Sound and volume", glyph: "volumeHigh", keywords: "audio output microphone" },
        { key: "bluetooth", name: "Bluetooth", glyph: "bluetooth", keywords: "devices pair headphones" },
        { key: "silence", name: "Do not disturb", glyph: "doNotDisturb", keywords: "notifications silence" },
        { key: "system", name: "System monitor", glyph: "cpu", keywords: "cpu memory disk processes usage" },
        { key: "calendar", name: "Calendar and weather", glyph: "schedule", keywords: "date month forecast" },
        { key: "clipboard", name: "Clipboard", glyph: "clipboard", keywords: "copy paste history", words: ["clipboard"] }
    ].concat(session.map(function(action) {
        return { key: "session:" + action.key, name: action.label, glyph: action.icon, keywords: action.keywords };
    })).map(function(action) {
        return Object.assign({ type: "action", id: "action:" + action.key, details: "Shell" }, action);
    });
}

// on the scale of ApplicationSearch.applicationMatchScore, one step below: with the same match,
// an application comes first
function actionScore(action, query) {
    const typed = (action.words || []).some(function(word) {
        return query.length >= 3 && (word.startsWith(query) || query.split(/\s+/)[0] === word);
    });
    if (typed)
        return 13000;
    const name = action.name.toLowerCase();
    if (name === query)
        return 11900;
    if (name.startsWith(query))
        return 9400;
    if (name.split(/\s+/).some(function(word) { return word.startsWith(query); }))
        return 8400;
    if ((action.keywords || "").split(/\s+/).some(function(word) { return word.startsWith(query); }))
        return 7100;
    return query.length >= 3 && name.includes(query) ? 7000 : -1;
}

// the result that searches files for what's typed
function findResult(terms) {
    return { type: "find", id: "find", name: "Search files and folders for “" + terms + "”", glyph: "search", details: "/", terms: terms };
}

// puts results in named groups, in this order: [[title, results], …]; empty ones disappear.
// The list shows a title wherever the group changes
function grouped(groups) {
    const results = [];
    groups.forEach(function(group) {
        group[1].forEach(function(item) { results.push(Object.assign({}, item, { group: group[0] })); });
    });
    return results;
}

function searchGroups(applications, actions, terms) {
    const query = terms.toLowerCase();
    const hits = applications.concat(actions.map(function(action) {
        return Object.assign({}, action, { score: actionScore(action, query) });
    }).filter(function(action) { return action.score >= 0; })).sort(function(a, b) { return b.score - a.score; });
    const rest = hits.slice(1);
    return grouped([
        ["Top hit", hits.slice(0, 1)],
        ["Apps", rest.filter(function(item) { return item.type === "app"; }).slice(0, 12)],
        ["Actions", rest.filter(function(item) { return item.type === "action"; }).slice(0, 5)],
        ["Files", [findResult(terms)]]
    ]);
}

function fileGroups(hits, withTopHit) {
    const rest = withTopHit ? hits.slice(1) : hits;
    return grouped([
        ["Top hit", withTopHit ? hits.slice(0, 1) : []],
        ["Folders", rest.filter(function(item) { return item.isDirectory; })],
        ["Files", rest.filter(function(item) { return !item.isDirectory; })]
    ]);
}

// "/" with a slash further on is a path: { directory, filter }, the directory absolute; null
// otherwise. Paths are from the home directory, or from the root with a second slash
function pathQuery(terms, home) {
    const slash = terms.lastIndexOf("/");
    if (slash < 0)
        return null;
    const typed = terms.slice(0, slash);
    let directory = home + "/" + typed;
    if (typed === "~" || typed.startsWith("~/"))
        directory = home + typed.slice(1);
    else if (typed.startsWith("/"))
        directory = typed;
    return { directory: directory.replace(/\/+$/, "") || "/", filter: terms.slice(slash + 1).toLowerCase() };
}

// what to type to be inside that folder
function folderQuery(path, home) {
    return "/" + (path.startsWith(home + "/") ? path.slice(home.length + 1) : path) + "/";
}
