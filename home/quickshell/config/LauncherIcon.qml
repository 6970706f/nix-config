import QtQuick

// The vector icon of a launcher row that isn't an app: command, calculator, web, folder or file.
Canvas {
    id: root

    required property var item

    onItemChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    Component.onCompleted: requestPaint()

    function fileIconKind(item) {
        if (!item)
            return "generic";
        if (item.type === "directory" || item.isDirectory)
            return "folder";

        const filename = String(item.name || String(item.path || "").split("/").pop()).toLowerCase();
        const path = String(item.path || filename).toLowerCase();
        const dot = filename.lastIndexOf(".");
        const ext = dot > 0 ? filename.slice(dot + 1) : "";
        const has = function(values) { return values.indexOf(ext) >= 0; };

        if (has(["pdf"])) return "pdf";
        if (has(["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif", "tif", "tiff", "ico"])) return "image";
        if (has(["mp4", "mkv", "webm", "mov", "avi", "m4v", "mpeg", "mpg", "ogv"])) return "video";
        if (has(["mp3", "wav", "flac", "ogg", "opus", "m4a", "aac", "wma"])) return "audio";
        if (has(["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst", "tgz", "deb", "rpm"])) return "archive";
        if (has(["ods", "xls", "xlsx", "csv", "tsv"])) return "spreadsheet";
        if (has(["odp", "ppt", "pptx", "key"])) return "presentation";
        if (has(["ttf", "otf", "woff", "woff2"])) return "font";
        if (has(["qml", "js", "mjs", "ts", "jsx", "tsx", "json", "xml", "html", "htm", "css", "scss", "c", "h", "cpp", "hpp", "cs", "py", "sh", "bash", "zsh", "lua", "rs", "go", "java", "kt", "php", "rb", "sql", "nix", "yml", "yaml", "toml", "ini", "conf", "config", "gitignore", "dockerfile"])) return "code";
        if (has(["odt", "doc", "docx", "rtf", "md", "txt", "log", "rst"])) return "document";
        if (filename === "makefile" || filename === "dockerfile" || filename === "justfile" || path.endsWith("/makefile")) return "code";
        if (has(["exe", "appimage", "bin", "desktop"]) || filename.endsWith(".sh")) return "executable";
        return "generic";
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.strokeStyle = Theme.iris.toString();
        ctx.fillStyle = Theme.iris.toString();
        ctx.lineWidth = 1.7;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
            
        if (root.item.type === "command") {
            // Terminal window, prompt chevron and cursor.
            ctx.strokeRect(3.5, 4.5, 23, 21);
            ctx.beginPath();
            ctx.moveTo(8, 10);
            ctx.lineTo(12, 13.5);
            ctx.lineTo(8, 17);
            ctx.moveTo(14.5, 17);
            ctx.lineTo(20, 17);
            ctx.stroke();
        } else if (root.item.type === "calculator") {
            // Calculator outline, display and four clear key marks.
            ctx.strokeRect(6.5, 2.5, 17, 25);
            ctx.strokeRect(9.5, 5.5, 11, 5);
            ctx.beginPath();
            ctx.moveTo(10, 14);
            ctx.lineTo(12, 14);
            ctx.moveTo(17, 14);
            ctx.lineTo(19, 14);
            ctx.moveTo(10, 18);
            ctx.lineTo(12, 18);
            ctx.moveTo(17, 18);
            ctx.lineTo(19, 18);
            ctx.moveTo(10, 22);
            ctx.lineTo(12, 22);
            ctx.moveTo(17, 22);
            ctx.lineTo(19, 22);
            ctx.stroke();
        } else if (root.item.type === "web") {
            // Magnifying glass for web and GitHub search.
            ctx.beginPath();
            ctx.arc(12, 12, 7, 0, Math.PI * 2);
            ctx.moveTo(17.2, 17.2);
            ctx.lineTo(23.5, 23.5);
            ctx.stroke();
        } else if (root.item.type === "directory"
                || root.fileIconKind(root.item) === "folder") {
            // Folder with a top tab.
            ctx.beginPath();
            ctx.moveTo(3.5, 8.5);
            ctx.lineTo(11, 8.5);
            ctx.lineTo(13.5, 11.5);
            ctx.lineTo(26.5, 11.5);
            ctx.lineTo(24.5, 25.5);
            ctx.lineTo(4.5, 25.5);
            ctx.closePath();
            ctx.moveTo(3.5, 8.5);
            ctx.lineTo(5, 23.5);
            ctx.stroke();
        } else {
            // Folded-corner document, customized by file type.
            const kind = root.fileIconKind(root.item);
            ctx.beginPath();
            ctx.moveTo(7, 3);
            ctx.lineTo(18, 3);
            ctx.lineTo(24, 9);
            ctx.lineTo(24, 27);
            ctx.lineTo(7, 27);
            ctx.closePath();
            ctx.moveTo(18, 3);
            ctx.lineTo(18, 9);
            ctx.lineTo(24, 9);
            ctx.stroke();
            
            if (kind === "image") {
                ctx.strokeRect(10, 13, 11, 8);
                ctx.beginPath();
                ctx.arc(18, 15.5, 1.2, 0, Math.PI * 2);
                ctx.moveTo(11, 20);
                ctx.lineTo(14.5, 16.5);
                ctx.lineTo(17, 19);
                ctx.lineTo(19, 17.5);
                ctx.lineTo(21, 20);
                ctx.stroke();
            } else if (kind === "pdf") {
                ctx.font = "bold 6px sans-serif";
                ctx.fillText("PDF", 9, 19);
                ctx.beginPath();
                ctx.moveTo(10, 22);
                ctx.lineTo(21, 22);
                ctx.stroke();
            } else if (kind === "code") {
                ctx.beginPath();
                ctx.moveTo(13, 14);
                ctx.lineTo(10, 17);
                ctx.lineTo(13, 20);
                ctx.moveTo(18, 14);
                ctx.lineTo(21, 17);
                ctx.lineTo(18, 20);
                ctx.stroke();
            } else if (kind === "archive") {
                ctx.strokeRect(10, 13, 11, 9);
                ctx.beginPath();
                ctx.moveTo(15.5, 13);
                ctx.lineTo(15.5, 22);
                ctx.moveTo(14, 15);
                ctx.lineTo(17, 15);
                ctx.moveTo(14, 18);
                ctx.lineTo(17, 18);
                ctx.stroke();
            } else if (kind === "audio") {
                ctx.beginPath();
                ctx.moveTo(12, 20);
                ctx.lineTo(12, 14);
                ctx.lineTo(20, 12);
                ctx.lineTo(20, 19);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(10.5, 21, 2.5, 0, Math.PI * 2);
                ctx.arc(18.5, 19.5, 2.5, 0, Math.PI * 2);
                ctx.stroke();
            } else if (kind === "video") {
                ctx.strokeRect(10, 13, 11, 8);
                ctx.beginPath();
                ctx.moveTo(14, 15);
                ctx.lineTo(18, 17);
                ctx.lineTo(14, 19);
                ctx.closePath();
                ctx.stroke();
            } else if (kind === "spreadsheet") {
                ctx.strokeRect(10, 13, 11, 9);
                ctx.beginPath();
                ctx.moveTo(10, 16);
                ctx.lineTo(21, 16);
                ctx.moveTo(10, 19);
                ctx.lineTo(21, 19);
                ctx.moveTo(15.5, 13);
                ctx.lineTo(15.5, 22);
                ctx.stroke();
            } else if (kind === "presentation") {
                ctx.strokeRect(10, 13, 11, 7);
                ctx.beginPath();
                ctx.moveTo(15.5, 20);
                ctx.lineTo(15.5, 23);
                ctx.moveTo(12, 23);
                ctx.lineTo(19, 23);
                ctx.stroke();
            } else if (kind === "font") {
                ctx.font = "bold 10px sans-serif";
                ctx.fillText("Aa", 10, 20);
            } else if (kind === "executable") {
                ctx.beginPath();
                ctx.moveTo(12, 13);
                ctx.lineTo(12, 21);
                ctx.lineTo(19, 17);
                ctx.closePath();
                ctx.stroke();
            } else {
                // Generic document and text: content lines.
                ctx.beginPath();
                ctx.moveTo(10, 14);
                ctx.lineTo(21, 14);
                ctx.moveTo(10, 17.5);
                ctx.lineTo(21, 17.5);
                ctx.moveTo(10, 21);
                ctx.lineTo(19, 21);
                ctx.stroke();
            }
        }
    }
}
