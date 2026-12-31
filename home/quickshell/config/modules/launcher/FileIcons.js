.pragma library

// The kind of a file by its name, which is also the name of its glyph in style/Icons.qml.

const kinds = {
    pdf: ["pdf"],
    image: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif", "tif", "tiff", "ico"],
    video: ["mp4", "mkv", "webm", "mov", "avi", "m4v", "mpeg", "mpg", "ogv"],
    audioFile: ["mp3", "wav", "flac", "ogg", "opus", "m4a", "aac", "wma"],
    archive: ["zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst", "tgz", "deb", "rpm"],
    spreadsheet: ["ods", "xls", "xlsx", "csv", "tsv"],
    presentation: ["odp", "ppt", "pptx", "key"],
    fontFile: ["ttf", "otf", "woff", "woff2"],
    code: ["qml", "js", "mjs", "ts", "jsx", "tsx", "json", "xml", "html", "htm", "css", "scss", "c", "h", "cpp",
        "hpp", "cs", "py", "sh", "bash", "zsh", "lua", "rs", "go", "java", "kt", "php", "rb", "sql", "nix", "yml",
        "yaml", "toml", "ini", "conf", "config"],
    document: ["odt", "doc", "docx", "rtf", "md", "txt", "log", "rst"],
    executable: ["exe", "appimage", "bin", "desktop"]
};

function kind(name) {
    const lower = String(name || "").toLowerCase();
    if (["makefile", "dockerfile", "justfile"].indexOf(lower) >= 0)
        return "code";
    const dot = lower.lastIndexOf(".");
    const extension = dot > 0 ? lower.slice(dot + 1) : "";
    for (const candidate in kinds) {
        if (kinds[candidate].indexOf(extension) >= 0)
            return candidate;
    }
    return "file";
}
