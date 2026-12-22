.pragma library
.import "uq-page.js" as UqPage

// The uQview page's pure rules: what each answer of the `uqview` command means for the page.
// No Qt calls (tests/uq/logic.test.mjs runs it under Node).

var SORTS = [
    { value: "name", label: "Name" },
    { value: "date", label: "Date changed" },
    { value: "size", label: "Size" }
];
var BACKGROUNDS = [
    { value: "theme", label: "Theme colour" },
    { value: "black", label: "Black" },
    { value: "checker", label: "Checkerboard" }
];
var MARKUP_SAVES = [
    { value: "copy", label: "As a copy beside it" },
    { value: "overwrite", label: "Over the original" }
];

function labels(list) {
    return list.map(function (o) { return o.label; });
}

function indexOf(list, value) {
    for (var i = 0; i < list.length; i++)
        if (list[i].value === value)
            return i;
    return 0;
}

// The settings from `config` (or `config-set`'s `config`), or null when the answer failed.
function config(result) {
    if (!result || result.error !== undefined || result.code !== 0 || !result.output)
        return null;
    var o = result.output.config !== undefined ? result.output.config : result.output;
    return typeof o === "object" && o !== null && o.sort !== undefined ? o : null;
}

// The words `config-set` takes for a switch.
function onOff(b) {
    return b ? "on" : "off";
}

// `default`'s answer as {isDefault, current, pdf, pdfCurrent} ("" for none), or null when it
// failed.
function defaultState(result) {
    if (!result || result.error !== undefined || result.code !== 0 || !result.output)
        return null;
    var o = result.output;
    return {
        isDefault: o["default"] === true,
        current: String(o.current || ""),
        pdf: o.pdf === true,
        pdfCurrent: String(o.pdf_current || "")
    };
}

// "Gwenview" from "org.kde.gwenview.desktop", "Okular" from "okularApplication_pdf.desktop":
// the line under a Default row.
function appName(desktopId) {
    var id = String(desktopId || "").replace(/\.desktop$/, "");
    if (id === "")
        return "";
    var last = id.split(".").pop().replace(/Application_\w+$/, "");
    return last.charAt(0).toUpperCase() + last.slice(1);
}

// The line under the pictures row (`pdf` false) or the PDFs row (`pdf` true).
function defaultLine(state, pdf) {
    var what = pdf ? "PDFs" : "pictures";
    if (state === null)
        return "Couldn't check which app opens " + what + ".";
    var is = pdf ? state.pdf : state.isDefault;
    var current = pdf ? state.pdfCurrent : state.current;
    var What = what.charAt(0).toUpperCase() + what.slice(1);
    if (is)
        return What + " open in uQview.";
    if (current === "")
        return "No app is set to open " + what + ".";
    return What + " open in " + appName(current) + ".";
}

// A failed command's message for the page.
function problem(result) {
    if (!result)
        return "No answer";
    if (result.cancelled)
        return "";
    if (result.output && result.output.error)
        return String(result.output.error);
    return result.error !== undefined ? String(result.error) : "";
}

// The rows that aren't at their default, {key: the default in words}, from the config's
// `defaults` (none from an older uQview): Settings marks them.
function changed(config) {
    var words = {};
    [["sort", SORTS], ["background", BACKGROUNDS], ["markup_save", MARKUP_SAVES]].forEach(function (w) {
        words[w[0]] = [w[1].map(function (o) { return o.value; }), labels(w[1])];
    });
    return UqPage.changedFrom(UqPage.asSettings(config, config && config.defaults), words);
}

// The default of `key` as `config-set` takes it.
function defaultArg(config, key) {
    var d = config.defaults[key];
    return typeof d === "boolean" ? onOff(d) : String(d);
}
