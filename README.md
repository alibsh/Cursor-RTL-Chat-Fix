# Cursor RTL Chat Fix

Fixes **Right-to-Left (RTL)** text in [Cursor](https://cursor.com) AI Chat for Arabic, Persian, and other RTL languages.

> **Tested on:** Cursor **3.5+** (Composer / Agent UI with `.markdown-root`, streamdown, and legacy `.anysphere-markdown-container-root`).

---

## Features

- RTL for **AI responses** (plain text and markdown in Composer)
- RTL for **user input** (prompt / Lexical editor)
- **Code blocks stay LTR**
- **Model picker / menus stay LTR**
- Works after restart — no DevTools paste each time
- Single file: **`rtl.js`** (CSS + JavaScript)

---

## Quick install (Windows)

1. Close Cursor completely (**File → Exit**).
2. Open PowerShell in this folder and run:

```powershell
.\install.ps1 -CursorOut "D:\programs\cursor\cursor\resources\app\out"
```

Change the path to your Cursor `out` folder if different.

3. Open Cursor again.

---

## Manual install

### 1. Find Cursor `out` folder

| OS | Typical path |
|----|--------------|
| **Windows** | `C:\Users\<USER>\AppData\Local\Programs\cursor\resources\app\out` |
| **Windows (custom)** | e.g. `D:\programs\cursor\cursor\resources\app\out` |
| **macOS** | `Cursor.app/Contents/Resources/app/out` |
| **Linux** | `.../resources/app/out` |

### 2. Copy `rtl.js`

Copy **`rtl.js`** from this repo to the **`out`** folder (same level as `main.js`):

```
.../resources/app/out/
├── main.js
├── rtl.js          ← here
└── vs/...
```

### 3. Patch `main.js`

Open **`main.js`**. After the first copyright comment block:

```
/*!--------------------------------------------------------
 * Copyright (C) Microsoft Corporation. All rights reserved.
 *--------------------------------------------------------*/
```

Paste the **entire contents** of **`main.patch.js`** on the next line (one line, no line breaks inside).

Or copy from here:

```js
import{createRequire}from"module";import{fileURLToPath}from"url";const _require=createRequire(import.meta.url);const _dirname=fileURLToPath(new URL(".",import.meta.url));(function(){var fs=_require("fs"),path=_require("path"),electron=_require("electron");var rtlPath=path.join(_dirname,"rtl.js");var rtlScript="";try{rtlScript=fs.readFileSync(rtlPath,"utf-8");}catch(e){}if(!rtlScript)return;var hooked=new WeakSet();function inject(wc){if(!wc||wc.isDestroyed())return;wc.executeJavaScript(rtlScript).catch(function(){});}function hookWindow(win){if(!win||!win.webContents||hooked.has(win))return;hooked.add(win);var wc=win.webContents;wc.on("dom-ready",function(){inject(wc);});wc.on("did-finish-load",function(){inject(wc);});wc.on("did-navigate-in-page",function(){inject(wc);});}electron.app.on("browser-window-created",function(ev,win){hookWindow(win);});electron.app.whenReady().then(function(){electron.BrowserWindow.getAllWindows().forEach(hookWindow);});})();
```

### 4. Patch `workbench.html`

Open:

```
out/vs/code/electron-sandbox/workbench/workbench.html
```

Find:

```html
<link rel="stylesheet" href="../../../workbench/workbench.desktop.main.css">
```

Add **right after it**:

```html
		<!-- Cursor RTL Chat Fix -->
		<script src="../../../../rtl.js"></script>
```

### 5. Restart Cursor

Close completely and reopen.

---

## File layout

```
cursor_fix_rtl/
├── rtl.js           # RTL fix (CSS + JS)
├── main.patch.js    # One-line patch for main.js
├── install.ps1      # Windows auto-installer
├── README.md
└── LICENSE
```

After install:

```
.../cursor/resources/app/out/
├── main.js          # patched
├── rtl.js           # copied
└── vs/code/electron-sandbox/workbench/workbench.html   # patched
```

---

## How it works

1. **Glass UI (3.33+):** `molten/dist/renderer/index.html` loads `rtl.js` (main chat window).
2. **Classic IDE window:** `workbench.html` loads the same script.
3. **`main.js`** is only patched on Cursor **before 3.29.9**; on newer builds `install.ps1` leaves `main.js` alone.
4. **`rtl.js`** sets per-block RTL on chat (`.mg-md`, `[data-find-block]`, legacy `.markdown-root`, composer ProseMirror) and MD preview via CSS scoped to `editor-panel` / `file-tab-markdown-preview`.

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| AI text still LTR | Full restart (File → Exit). Re-run `install.ps1`. |
| Cursor won't start | Run `restore-main.ps1` (backup must be **same Cursor version**). On **3.29.9+**, `install.ps1` does not patch `main.js`. |
| Fix lost after update | Updates overwrite `workbench.html` and/or `molten/.../index.html`. Re-run `update.bat`. |
| `require is not defined` | Patch must use `import{createRequire}` — see `main.patch.js`. |

---

## Uninstall

1. Delete `out/rtl.js`
2. On Cursor **before 3.29.9**: remove the `import{createRequire}...` block from `main.js`, or run `restore-main.ps1`
3. On **3.29.9+**: `install.ps1` already keeps `main.js` clean; use `restore-main.ps1` only if startup broke
4. Remove the `<script src="../../../../rtl.js">` block from `workbench.html`
5. Restart Cursor

---

## Note

- Unofficial fix — not affiliated with Cursor.
- App file edits may be reset on Cursor updates. Keep backups.

---

## License

MIT

---

## About

Fixes RTL in Cursor AI Chat | حل مشكلة عرض النصوص العربية من اليمين لليسار في Cursor
