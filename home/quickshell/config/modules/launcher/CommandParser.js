.pragma library

// The launcher's ">" command mode: splits a line into argv without a shell and
// classifies it. needsConfirmation is a UI guard against obvious mistakes, not a
// sandbox: commands run with the user's privileges either way.

function baseName(path) {
    const parts = String(path || "").split("/");
    return parts[parts.length - 1];
}

function parseCommandLine(commandLine) {
    const input = String(commandLine || "").trim();
    if (/[\n\r]/.test(input))
        return { valid: false, args: [], error: "Commands must fit on one line." };

    const args = [];
    let token = "";
    let quote = "";
    let escaping = false;
    let tokenStarted = false;
    for (let i = 0; i < input.length; i++) {
        const character = input[i];
        if (escaping) {
            token += character;
            escaping = false;
            tokenStarted = true;
            continue;
        }
        if (character === "\\") {
            escaping = true;
            tokenStarted = true;
            continue;
        }
        if (quote) {
            if (character === quote)
                quote = "";
            else
                token += character;
            tokenStarted = true;
            continue;
        }
        if (character === "'" || character === '"') {
            quote = character;
            tokenStarted = true;
            continue;
        }
        if (";|&`$<>".includes(character))
            return { valid: false, args: [], error: "Shell operators are disabled. Use one command and its arguments." };
        if (/\s/.test(character)) {
            if (tokenStarted) {
                args.push(token);
                token = "";
                tokenStarted = false;
            }
            continue;
        }
        token += character;
        tokenStarted = true;
    }
    if (escaping || quote)
        return { valid: false, args: [], error: "Unclosed quote or escape in command." };
    if (tokenStarted)
        args.push(token);
    if (args.length === 0 || args[0].length === 0)
        return { valid: false, args: [], error: "Type a command after >" };
    return { valid: true, args: args, error: "" };
}

const dangerousCommands = ["sudo", "sudoedit", "doas", "pkexec", "su", "rm", "rmdir", "mkfs", "dd", "wipefs", "shred", "shutdown", "reboot", "poweroff", "halt", "fdisk", "parted", "cryptsetup"];

function commandNeedsConfirmation(args) {
    if (!args || args.length === 0)
        return false;
    const command = baseName(args[0]).toLowerCase();
    if (dangerousCommands.indexOf(command) >= 0 || command.startsWith("mkfs."))
        return true;
    if (["sh", "bash", "zsh", "dash", "fish"].indexOf(command) >= 0
        && args.slice(1).some(function(argument) {
            return argument === "--command" || /^-[^-]*c/.test(argument);
        }))
        return true;
    if (["python", "python2", "python3", "node", "nodejs", "ruby", "perl", "php", "lua"].indexOf(command) >= 0
        && args.slice(1).some(function(argument) {
            if (["python", "python2", "python3", "node", "nodejs"].indexOf(command) >= 0)
                return argument === "-c" || argument === "--eval" || argument === "-e";
            if (command === "php")
                return argument === "-r" || argument === "--run";
            return argument === "-e" || argument === "--eval";
        }))
        return true;
    if (args.some(function(argument) {
        const name = baseName(String(argument)).toLowerCase();
        return dangerousCommands.indexOf(name) >= 0 || name.startsWith("mkfs.");
    }))
        return true;
    if (command === "chmod" || command === "chown")
        return args.indexOf("-R") >= 0 || args.indexOf("--recursive") >= 0;
    if (command === "systemctl" && ["stop", "disable", "mask", "reboot", "poweroff", "halt"].indexOf(String(args[1] || "")) >= 0)
        return true;
    if (command === "nix-collect-garbage" && args.indexOf("-d") >= 0)
        return true;
    return false;
}

// harmless desktop actions that run as-is instead of in a held terminal
function commandRunsDirectly(args) {
    if (!args || args.length === 0)
        return false;
    const command = baseName(String(args[0])).toLowerCase();
    const subcommand = String(args[1] || "").toLowerCase();
    if (command === "xdg-open" || command === "notify-send")
        return true;
    if (command === "gio" && subcommand === "open")
        return true;
    if (command === "wpctl"
        && ["set-volume", "set-mute", "set-default"].indexOf(subcommand) >= 0)
        return true;
    if (command === "playerctl"
        && ["play", "pause", "play-pause", "stop", "next", "previous", "volume"].indexOf(subcommand) >= 0)
        return true;
    if (command === "brightnessctl" && subcommand === "set")
        return true;
    if (command === "hyprctl" && subcommand === "dispatch") {
        const field = '\\w+\\s*=\\s*(?:"[^"\\\\]*"|-?\\d+|true|false)';
        const options = '\\{\\s*' + field + '(?:\\s*,\\s*' + field + ')*\\s*\\}';
        return new RegExp('^hl\\.dsp\\.(?:window\\.(?:float|fullscreen|pin|pseudo|center)|focus)\\(\\s*(?:'
            + options + ')?\\s*\\)$').test(args.slice(2).join(" "));
    }
    return false;
}
