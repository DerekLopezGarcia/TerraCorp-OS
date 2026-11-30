-- Release notes shipped with the OS.
--
-- The kernel compares /var/version with the running version at boot. When they
-- differ it writes the notes for every version the node skipped into
-- /var/whatsnew.md, so an update can be read in-game with Files.
--
-- Keep one entry per released version, newest last. Bullets are plain text;
-- the file is Markdown and the pager does not interpret it.

return {
  order = {
    "0.3.21",
    "0.3.22",
    "0.3.23",
    "0.3.24",
    "0.3.25",
    "0.3.26",
    "0.3.27",
    "0.3.28",
    "0.3.29",
    "0.3.30",
    "0.3.31",
    "0.3.32",
    "0.3.33",
    "0.4.0",
    "0.4.1",
    "0.4.2",
    "0.4.4",
    "0.4.5",
    "0.4.7",
    "0.4.8",
    "0.4.9",
    "0.4.10",
    "0.4.11",
    "0.4.12",
    "0.4.13",
  },
  notes = {
    ["0.3.21"] = {
      "Lab: write Lua in the OS, run it, and read every run in /var/log/lab.log.",
      "Files previews whole files with a pager: Tab focuses it, PgUp/PgDn scroll.",
    },
    ["0.3.22"] = {
      "Lua interpreter with named sessions (:new, :use, :list, :reset).",
      "The environment survives between lines and the log names the session.",
    },
    ["0.3.23"] = {
      "Paste from the game clipboard with Insert (or middle click) in the Lab and the Terminal.",
      "Shift+arrows select; Ctrl+C and Ctrl+V use an OS clipboard.",
      "component.gpu and the other kinds resolve in the interpreter.",
    },
    ["0.3.24"] = {
      "=expr works without a space after = (it compiled as the name returncomponent).",
      "Ctrl and Shift stay held until released: repeated Shift+Enter and Shift+arrows work.",
    },
    ["0.3.25"] = {
      "The interpreter tries an expression before a statement, like OpenOS, so component.list() prints.",
      "Strings print quoted and tables with sorted keys instead of table: 0x...",
    },
    ["0.3.26"] = {
      "Long results wrap inside the pane instead of running off the right edge.",
      "A table result lists one entry per line.",
    },
    ["0.3.27"] = {
      "Select text with the mouse: press, drag, release; Ctrl+C copies.",
      "The script editor selects code too.",
    },
    ["0.3.28"] = {
      "Enter on an open block keeps the text and opens a line; it no longer clears the cell.",
      "History recalls a multi-line cell as one entry.",
    },
    ["0.3.29"] = {
      "Ctrl+C and Ctrl+V work on clients that send the control character as the key text.",
      "Enter on an empty interpreter cell opens a line.",
    },
    ["0.3.30"] = {
      "Tried to expose collectgarbage; it does not work in-game. Use 0.3.31.",
    },
    ["0.3.31"] = {
      "collectgarbage removed: OpenComputers does not expose it.",
      "The memory probe reads computer.freeMemory(); the harness matches the game.",
    },
    ["0.3.32"] = {
      "After an update the OS writes the notes of every version you skipped to /var/whatsnew.md.",
      "A notice points at it and Files opens it with the pager.",
    },
    ["0.3.33"] = {
      "fs.write and fs.append over the External Link failed in-game because of a wrong argument order; fixed.",
      "link.interval sets the link polling cadence from the bridge (1-60 s); it needs no reboot.",
      "lua runs a chunk over the link with full control, with the Lab environment and its output.",
    },
    ["0.4.0"] = {
      "No visible changes: this release records the in-game probe that opens the plant readout work.",
      "Items, fluids, energy and drawer redstone now read with measured formats and a 50 ms cost per call.",
    },
    ["0.4.1"] = {
      "Plant: a local readout of line-boundary stocks with items, fluids and level alarms.",
      "A line is a black box: one input and one output stock; the machines inside are not read.",
      "The readout runs on one component call per second and makes none while the line is idle.",
      "Groundwork: the data-only /etc/lines/<line>.line parser (stock in/out, rules, items and fluids).",
    },
    ["0.4.2"] = {
      "Mirror: the plant readout now answers the External Link with plant.status, snapshot, delta and alarms.",
      "A reply larger than one frame is paged and reassembled; the bridge keeps the last parsed reply of each kind.",
      "The delta cursor only moves when a visible value changed, so idle scans no longer force a resync.",
    },
    ["0.4.4"] = {
      "History: a bounded ring keeps two hours of samples per stock and computes items/min and mB/min.",
      "STALLED fires when a stock marked flow does not move; TREND fires when its rate changes by the configured percentage.",
      "The ring is stored in /var/plant/history.tsv, survives a reboot and compacts so it never grows without a cap.",
      "Plant shows the rate next to the total; plant.snapshot carries rate and trend per stock.",
    },
    ["0.4.5"] = {
      "Book: the operated recipes live in /etc/recipes.tsv and /etc/recipe-io.tsv; line programs add their rules.",
      "plan() walks the chain, names the bottleneck and lists the shortfall against the cached stock.",
      "Calibration marks a recipe declared, verified or suspect; a contradicted quantity plans with the measured ratio.",
      "plant.book and plant.plan expose the book and the plan over the External Link, still read-only.",
    },
    ["0.4.7"] = {
      "MCP: a read-only stdio server next to the bridge answers plant situation, stock, alarm, history, plan, path, recipe and audit questions.",
      "Every answer cites the verb it came from; a missing reading is an error, never a zero.",
      "plant.history and plant.paths expose the sample ring and the semantic paths without UUIDs.",
    },
    ["0.4.8"] = {
      "Halls: /etc/halls.tsv names each computer and the merged view prefixes stocks with their hall; a missing hall is offline, not dropped.",
      "Gates: desired setpoints in /var/gates.tsv, local interlocks for empty input and full output, and DISOBEDIENT LINE after repeated refusals.",
      "Move: a bounded transfer by item name through a transposer, reporting what actually moved.",
      "The second hall, the gate and the transport are not built yet: these modules ship harness-tested and their in-game run is pending.",
    },
    ["0.4.9"] = {
      "DNS1: a line node publishes its registry on port 4201; the master caches it and the DNS app lists nodes, edits docs and runs status.",
      "DNS1 nodes expose state and an inbox, persist them under /var/dns and keep the master's catalog across restarts.",
      "Line node: a small OS on a floppy installs itself onto a hard disk and never writes to the floppy, so one floppy commissions every computer.",
      "Flash the installer from the master: open Nodes, put a floppy in a disk drive and press I twice. The medium leaves with the master's address already configured.",
      "The cluster is gone: no racks, no provisioning, no Relay, no waves and no Vault. A node reads its line, raises its own alarms and publishes its status to the master.",
      "A line names itself after what it produces (EV Machine Casing becomes ev-machine-casing) and the master's node registry is the DNS: rename it in Nodes and the node adopts the name.",
      "Nodes shows the DNS table with rename, ping and forget; Lines edits a line's level thresholds and pushes them to the node, which keeps them and still alarms with the master gone.",
      "Configuration over the link: the node only accepts plant.tsv, stocks.tsv and paths.tsv, never a path, and reloads the plant after writing.",
    },
    ["0.4.10"] = {
      "Settings → DNS: choose Off, Master or Client, set the master address, port and transport, and apply without rebooting.",
      "Master mode shows this computer's full address so a second machine can be pointed at it; leaving Master asks for confirmation because the catalog stops being served.",
      "A failed DNS start restores the previous mode and reports why, and the master cache survives a trip through Off.",
      "The headless publisher is now the slave role; line remains a legacy alias so 0.4.9 volumes still boot.",
    },
    ["0.4.11"] = {
      "Installer: every writable disk is listed with its label, address, free space and state, and the target is chosen with the arrow keys and Enter.",
      "A headless computer takes the empty disk with the most free space and never a full one; the floppy is only read, so one medium installs every node.",
      "The medium carries the node payload (26 files, 244.0 KB of the 512 KB floppy) and tc.installer accepts a prepared file list, so the image is copied once.",
    },
    ["0.4.12"] = {
      "Renderer: on a card that supports it the screen runs at depth 8 with the 256-colour palette, the theme owns the 16 editable entries, and depth 4 stays the fallback.",
      "Windows carry a one-cell shadow, half-cell frame corners and an alpha notice panel, and the top bar is an accent gradient instead of one solid colour.",
      "Motion runs on uptime: a window title bar and the notice ease in, the frame budget halves the animated rate when a frame is slow, and Settings exposes the frame rate.",
    },
    ["0.4.13"] = {
      "Fix: a node without computer.realTime crashed on boot (kernel.lua:377). The frame budget now times itself with uptime and widens the slow-frame threshold to two ticks.",
      "The console tps command says the node has no wall clock instead of waiting forever for a first sample.",
      "Harness: test:faults boots three scenarios with --no-realtime so the missing clock cannot regress again.",
    },
  },
}
