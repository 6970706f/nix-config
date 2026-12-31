.pragma library

// Application and file search for the launcher: matching, scoring and ranking.
// Pure functions; launcher state (history, counts, home) is passed in.

function fileName(path) {
    const parts = String(path || "").split("/");
    return parts.length > 0 ? parts[parts.length - 1] : String(path || "");
}

function isHiddenPath(path) {
    return String(path || "").split("/").some(function(part) {
        return part.length > 0 && part.startsWith(".");
    });
}

// app-index prints NUL-separated "f|d<TAB>path" records; `skipped` are paths to leave out
function parseIndex(output, limit, skipped) {
    const records = String(output || "").split("\u0000");
    const entries = [];
    const seen = ({});
    skipped.forEach(function(path) { seen[path] = true; });
    for (let i = 0; i < records.length && entries.length < limit; i++) {
        const separator = records[i].indexOf("\t");
        if (separator < 1)
            continue;
        const kind = records[i].slice(0, separator);
        const path = records[i].slice(separator + 1).replace(/\r$/, "");
        if ((kind !== "f" && kind !== "d") || !path || seen[path] || isHiddenPath(path))
            continue;
        seen[path] = true;
        entries.push(fileResult(path, kind === "d"));
    }
    return entries;
}

function fileResult(path, isDirectory) {
    return {
        type: isDirectory ? "directory" : "file",
        id: "file:" + path,
        name: fileName(path),
        path: path,
        isDirectory: isDirectory
    };
}

function applicationResult(entry) {
    return {
        type: "app",
        id: entry.id,
        name: entry.name || entry.id,
        icon: entry.icon || "application-x-executable",
        details: entry.genericName || entry.comment
            || String((entry.categories || [])[0] || "Application"),
        categories: entry.categories || [],
        entry: entry
    };
}

function sortByUsage(applications, counts) {
    return [...applications].sort(function(first, second) {
        const firstCount = Number(counts[first.id] || 0);
        const secondCount = Number(counts[second.id] || 0);
        return secondCount - firstCount
            || String(first.name || first.id).localeCompare(String(second.name || second.id));
    });
}

function applicationMatchScore(entry, query) {
    const name = String(entry.name || "").toLowerCase();
    const id = String(entry.id || "").replace(/\.desktop$/i, "").toLowerCase();
    const generic = String(entry.genericName || "").toLowerCase();
    const comment = String(entry.comment || "").toLowerCase();
    const keywords = (entry.keywords || []).join(" ").toLowerCase();
    const categories = (entry.categories || []).join(" ").toLowerCase();
    const command = (entry.command || []).join(" ").toLowerCase();
    const searchable = [name, id, generic, comment, keywords, categories, command].join(" ");
    const terms = query.split(/\s+/).filter(function(term) { return term.length > 0; });

    if (name === query || id === query)
        return 12000;
    if (name.startsWith(query) || id.startsWith(query))
        return 9500;
    if (name.split(/\s+/).some(function(word) { return word.startsWith(query); }))
        return 8500;
    if (name.includes(query) || id.includes(query))
        return 7200;
    if (generic === query)
        return 6200;
    if (generic.includes(query))
        return 5000;
    if (terms.length > 0 && terms.every(function(term) { return searchable.includes(term); })) {
        if (keywords.includes(query)) return 4000;
        if (command.includes(query)) return 3600;
        if (categories.includes(query)) return 3000;
        return 2800;
    }
    if (comment.includes(query))
        return 2200;
    return -1;
}

function fileMatchScore(file, query, homeDirectory) {
    const normalizedQuery = String(query || "").toLowerCase();
    const name = String(file.name || "").toLowerCase();
    const path = String(file.path || "").toLowerCase();
    const normalizedPathQuery = normalizedQuery.startsWith("~/") && homeDirectory.length > 0
        ? (homeDirectory + normalizedQuery.slice(1)).toLowerCase()
        : normalizedQuery;
    if (path === normalizedPathQuery)
        return 7600;
    if (normalizedPathQuery.indexOf("/") >= 0 && path.endsWith("/" + normalizedPathQuery))
        return 7300;
    if (name === normalizedQuery)
        return 6900;
    if (name.startsWith(normalizedQuery))
        return 5600;

    const terms = normalizedQuery.split(/\s+/).filter(function(term) { return term.length > 0; });
    if (terms.length > 1 && terms.every(function(term) { return name.includes(term); }))
        return 4900;
    if (name.includes(normalizedQuery))
        return 4300;
    if (path.includes(normalizedPathQuery))
        return 3200;
    const pathTerms = normalizedPathQuery.split(/\s+/).filter(function(term) { return term.length > 0; });
    if (pathTerms.length > 1 && pathTerms.every(function(term) { return path.includes(term); }))
        return 2800;
    return -1;
}

function historyBoost(history, type, key, now) {
    const storedType = type === "directory" ? "file" : type;
    const item = history.find(function(historyItem) {
        return historyItem.type === storedType
            && (storedType === "app" ? historyItem.id === key : historyItem.path === key);
    });
    if (!item)
        return 0;
    const countBoost = Math.min(100, Number(item.count || 1) * 12);
    const age = Math.max(0, now - Number(item.lastUsed || 0));
    const recentBoost = age < 86400000 ? 140 : (age < 604800000 ? 70 : 0);
    return countBoost + recentBoost;
}

// apps and indexed files for a plain search, best first
function rankResults(applications, files, query, options) {
    // each app is scored once; the ones that don't match are left out
    const appResults = [];
    for (let i = 0; i < applications.length; i++) {
        const entry = applications[i];
        const score = applicationMatchScore(entry, query);
        if (score < 0)
            continue;
        appResults.push(Object.assign(applicationResult(entry), {
            score: score + historyBoost(options.history, "app", entry.id, options.now)
        }));
    }

    const fileResults = [];
    for (let i = 0; i < files.length; i++) {
        const file = files[i];
        const score = fileMatchScore(file, query, options.homeDirectory);
        if (score < 0)
            continue;
        fileResults.push(Object.assign({}, file, {
            score: score + historyBoost(options.history, "file", file.path, options.now)
        }));
    }

    return appResults.concat(fileResults).sort(function(first, second) {
        return second.score - first.score
            || String(first.name || "").localeCompare(String(second.name || ""));
    }).slice(0, 50);
}
