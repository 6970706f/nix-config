pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Runtime preferences: the defaults and types declared in Nix (Schema, from
// home/quickshell/settings.nix) with the user's overrides from Host.settingsFile on top.
// This is the only writer of that file; the settings app and `qs ipc call settings …` go
// through set()/reset(). Consumers read `values["<key>"]` and follow it live.
//
// File: {"version": N, "values": {"<key>": value, …}}, holding only keys that differ from
// their default. Unknown keys are kept as they are (a newer or older build may know them).
// The file is never written when it can't be trusted: invalid JSON (someone edited it by
// hand) or a version newer than this build (after a rollback) leave it read-only.
Singleton {
    id: root

    readonly property var schema: Schema.keys
    // what the file holds under "values", including keys this build doesn't know
    property var stored: ({})
    // effective value of every declared key
    readonly property var values: {
        const effective = {};
        for (const key in root.schema) {
            const checked = root.validate(key, root.stored[key]);
            effective[key] = checked.ok ? checked.value : root.schema[key].default;
        }
        return effective;
    }
    property bool writable: true
    // why the file is read-only, or which stored values were ignored
    readonly property var problems: {
        const found = root.fileProblems.slice();
        for (const key in root.stored) {
            if (root.schema[key] === undefined)
                continue;
            const checked = root.validate(key, root.stored[key]);
            if (!checked.ok)
                found.push(key + ": " + checked.error + "; using the default");
        }
        return found;
    }
    property var fileProblems: []
    property bool fileMissing: false

    function get(key) {
        return root.values[key];
    }

    // "" when the value is now in effect, otherwise why not
    function set(key, value) {
        if (!root.writable)
            return "settings are read-only: " + root.fileProblems.join("; ");
        if (root.schema[key] === undefined)
            return "unknown setting " + key;
        const checked = root.validate(key, value);
        if (!checked.ok)
            return checked.error;

        const next = Object.assign({}, root.stored);
        // only differences from the default are stored
        if (JSON.stringify(checked.value) === JSON.stringify(root.schema[key].default))
            delete next[key];
        else
            next[key] = checked.value;
        root.stored = next;
        saveTimer.restart();
        return "";
    }

    function reset(key) {
        if (root.stored[key] === undefined)
            return "";
        if (!root.writable)
            return "settings are read-only: " + root.fileProblems.join("; ");
        const next = Object.assign({}, root.stored);
        delete next[key];
        root.stored = next;
        saveTimer.restart();
        return "";
    }

    // { ok, value, error } for a value of the key's declared type
    function validate(key, value) {
        const spec = root.schema[key];
        if (value === undefined)
            return { ok: false, error: "not set" };
        const fail = function(error) { return { ok: false, error: error }; };
        switch (spec.type) {
        case "bool":
            return typeof value === "boolean" ? { ok: true, value: value } : fail("expected true or false");
        case "int":
        case "number":
            if (typeof value !== "number" || !isFinite(value))
                return fail("expected a number");
            if (spec.type === "int" && !Number.isInteger(value))
                return fail("expected a whole number");
            if (spec.min !== null && value < spec.min)
                return fail("must be at least " + spec.min);
            if (spec.max !== null && value > spec.max)
                return fail("must be at most " + spec.max);
            if (spec.choices.length > 0 && spec.choices.indexOf(value) < 0)
                return fail("expected one of " + spec.choices.join(", "));
            return { ok: true, value: value };
        case "string":
            if (typeof value !== "string")
                return fail("expected text");
            if (spec.pattern !== null && !new RegExp(spec.pattern).test(value))
                return fail("doesn't match " + spec.pattern);
            return { ok: true, value: value };
        case "enum":
            return spec.choices.indexOf(value) >= 0 ? { ok: true, value: value } : fail("expected one of " + spec.choices.join(", "));
        case "stringList":
            return Array.isArray(value) && value.every(function(item) { return typeof item === "string"; })
                ? { ok: true, value: value.slice() }
                : fail("expected a list of text");
        }
        return fail("unknown type " + spec.type);
    }

    // a path from a setting: "~" or "~/…" is the home directory
    function expandPath(path) {
        const home = String(Quickshell.env("HOME") || "");
        const text = String(path || "");
        if (text === "~")
            return home;
        return text.startsWith("~/") ? home + text.slice(1) : text;
    }

    // older files are upgraded in memory and written in the new format on the next change
    function migrate(values, fromVersion) {
        // no format changes yet: version 1 is the first
        return values;
    }

    function load() {
        const text = String(file.text());
        root.fileMissing = false;
        if (text.trim().length === 0) {
            root.stored = {};
            root.fileProblems = [];
            root.writable = true;
            return;
        }
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (error) {
            root.stored = {};
            root.fileProblems = [Host.settingsFile + " is not valid JSON (" + error.message + "); using the defaults"];
            root.writable = false;
            return;
        }
        if (!parsed || typeof parsed !== "object" || typeof parsed.values !== "object" || parsed.values === null) {
            root.stored = {};
            root.fileProblems = [Host.settingsFile + " has no \"values\" object; using the defaults"];
            root.writable = false;
            return;
        }
        const version = Number(parsed.version || 1);
        if (version > Schema.version) {
            // written by a newer build: read what still validates, but leave the file alone
            root.stored = parsed.values;
            root.fileProblems = [Host.settingsFile + " is from a newer version (" + version + " > " + Schema.version + ")"];
            root.writable = false;
            return;
        }
        root.stored = version < Schema.version ? root.migrate(parsed.values, version) : parsed.values;
        root.fileProblems = [];
        root.writable = true;
    }

    function save() {
        if (!root.writable)
            return;
        const sorted = {};
        Object.keys(root.stored).sort().forEach(function(key) {
            sorted[key] = root.stored[key];
        });
        file.setText(JSON.stringify({ version: Schema.version, values: sorted }, null, 2) + "\n");
    }

    FileView {
        id: file
        path: Host.settingsFile
        blockLoading: true
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.load()
        onLoadFailed: {
            // no file yet: everything is at its default
            root.stored = {};
            root.fileProblems = [];
            root.writable = true;
            root.fileMissing = true;
        }
        onSaveFailed: function(error) {
            console.warn("Settings: couldn't write", Host.settingsFile + ":", FileViewError.toString(error));
        }
    }

    // a file that doesn't exist can't be watched: look again until it does (hand-made, or
    // created by our own first save)
    Timer {
        interval: 2000
        repeat: true
        running: root.fileMissing
        onTriggered: file.reload()
    }

    Timer {
        id: saveTimer
        interval: 300
        onTriggered: root.save()
    }
}
