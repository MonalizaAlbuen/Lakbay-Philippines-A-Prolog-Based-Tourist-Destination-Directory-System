# Tourism Information and Destination Directory System

A SWI-Prolog application with an HTML/CSS/JavaScript interface that opens in your browser. Prolog runs a local server at http://127.0.0.1:8080 and continues to manage the existing destination data. No Node.js installation or frontend build is required. The original XPCE desktop interface is also available.

## Run in VS Code

1. Open this folder in VS Code using **File > Open Folder**.
2. Install the Windows version of [SWI-Prolog](https://www.swi-prolog.org/Download.html) with XPCE if needed. It is already installed on the machine used to create this project.
3. Open **Terminal > New Terminal** and run `swipl --version`. If the command is missing, restart VS Code after installation or add `C:\Program Files\swipl\bin` to PATH.
4. Press **Ctrl+Shift+B** to run the included **Run Tourism GUI** task, or enter:

```powershell
swipl -s tourism_web.pl -g main
```

If PATH is not configured, use this PowerShell command:

```powershell
& 'C:\Program Files\swipl\bin\swipl.exe' -s tourism_web.pl -g main
```

Keep the terminal running while using the browser. If the browser does not open automatically, visit http://127.0.0.1:8080. Stop the server with Ctrl+C, then `a` at the Prolog interrupt prompt. Use only one app instance at a time to avoid overwriting changes. The server listens only on this computer.

For the original desktop version, run `swipl -s tourism.pl -g desktop_main`.

## Browser interface

### Tourist and admin access

Tourists can browse, search, sort, and view destination information and photos without an account. Only a signed-in admin can add, edit, delete, or upload photos.

On the first server launch, copy the **First admin setup code** from the terminal. Click **Admin login**, enter that code, and choose a username and a password of at least 12 characters. Later visits use the username and password only. Click **Log out** to return to tourist access. Sessions expire after 30 minutes of inactivity.

The password is stored as a salted hash in `data/admin.json`, never as plain text. Keep this file private. There is no default admin password and tourists cannot create additional admin accounts. For a forgotten password, stop the server and rename `data/admin.json` to a private backup; the next launch prints a new setup code. Restarting the process ends existing sessions. This access control applies to the browser interface; local source files and the original desktop app remain available to the project owner.

### Destination information

- Search and filter destinations instantly by text, category, and maximum daily budget.
- Open **View details** for descriptions, visitor tips, and an enlarged photo.
- Use **Add destination**, or **Edit destination** in the details dialog, to save entries.
- Optional visitor information includes address, directions, opening hours, entrance fees, and contact details. These appear in **View details** and are saved with the destination. Older records show **Not provided** for missing information. Enter applicable details through **Edit destination**; entrance fees can contain amounts, free admission, or multiple fee categories.
- Search also matches addresses and directions.
- Choose a JPG, PNG, GIF, or BMP photo up to 10 MB. Saved photos are copied into `data/images`; cancelling a form does not change saved data.
- Delete a destination from its details dialog after confirmation.
- The layout adapts to smaller screens, and dialogs support keyboard navigation and Escape to close.
- Existing `data/destinations.json` records and their photos are shared with the desktop version.

## Original desktop interface

- Search matches name, location, category or description, ignoring case.
- Select a category and optionally enter a maximum daily budget, then click **Search**. Filters combine together. **Reset** shows everything.
- Select a result to read its details and visitor tips.
- **Add** creates an entry. **Edit** changes the selected entry. All text fields are required; budgets must be nonnegative numbers.
- In **Add** or **Edit**, click **Choose image** to select a JPG, PNG, BMP or GIF photo, then **Save**. Photos are optional. **Remove image** clears the photo when you save. Cancel leaves the saved destination unchanged.
- Photos appear above the destination details, scaled to fit without stretching. Scroll the details panel to read longer text. Photos are copied to `data/images`; keep that folder together with `data/destinations.json` when backing up or moving the project. Existing records without photos still work. Replaced or removed image copies are retained in this folder.
- Click a destination photo under **A Closer Look** to open an enlarged, maximized viewer. Click **Close photo** to return. The viewer uses the original photo for a sharper preview and preserves its proportions.
- **Delete** asks for confirmation before removing the selected entry.
- Successful changes automatically save to `data/destinations.json`. This file loads on the next launch. Use one application instance at a time.

Eight Philippine destinations are supplied as educational sample data. Budgets are illustrative PHP per-person/day amounts excluding travel to the destination, not current quotes. Verify actual prices, opening times and travel conditions independently.

## Code guide

- `tourism_web.pl`: local HTTP server, JSON endpoints, and photo uploads; `main/0` opens the browser interface.
- `web/index.html`, `web/style.css`, `web/app.js`: responsive layout, styling, and browser interactions.
- `tourism.pl`: original XPCE GUI; `desktop_main/0` opens it, while `main/0` opens the browser interface.
- `directory.pl`: destination facts, combined search rules, validation and JSON persistence. Writes complete before in-memory records change; a temporary file protects the previous data from incomplete writes.
- `tourism_facts.pl`: additional visitor-information facts for the ten current destinations, with source URLs and a research date in comments. Missing fields in matching records load these defaults; explicitly saved values, including blank fields, take priority. Unknown fees or hours remain blank.
- `auth.pl`: initial admin setup, password hashing, session login/logout, and server-side write authorization.
- `tests.pl`: search, validation and persistence checks using an isolated temporary data file.
- `resize-photo.ps1`: Windows image-resizing helper used by the Prolog GUI to cache photo previews. Requires the built-in Windows PowerShell and .NET image library. Keep this file beside `tourism.pl`.
- `.vscode/tasks.json`: VS Code run and test tasks.

The knowledge base uses `destination(Id, Name, Province, Category, Budget, Description, BestTime, Tips)`. The search rule demonstrates Prolog unification, backtracking and conjunction of constraints.

Example queries after loading `tourism.pl`:

```prolog
?- init_store.
?- destination(Id, Name, Province, beach, Budget, _, _, _).
?- search('', nature, 2000, Id).
?- search('manila', all, '', Id).
```

## Check the project

```powershell
swipl -s tests.pl -g run_tests -t halt
swipl -s web_tests.pl -g run_tests -t halt
```

GUI toolkit reference: [official XPCE documentation](https://www.swi-prolog.org/packages/xpce/).
