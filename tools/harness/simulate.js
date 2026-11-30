// Run TerraCorp OS outside Minecraft and print the resulting screen.
//
//   node tools/harness/simulate.js [dashboard|console|files|settings|nodes|all] [--strict] [--fault=N] [--screen=WxH] [--color=4|8] [--no-realtime]
//
// Bundle src/ in memory, expose it as a boot volume to API-faithful fake
// components, and replay events. This smoke test does not replace in-game
// testing. `--fault=N` rejects the first N GPU writes; `--screen=WxH` simulates
// another display size; `--color=4|8` (`--depth-4` is an alias for 4) selects
// the screen colour depth; `--no-realtime` removes `computer.realTime`, which
// some sandboxes do not expose.

const { runScenario } = require("./runner");

const args = process.argv.slice(2);
const strict = args.includes("--strict");
const faultArg = args.find((arg) => arg.startsWith("--fault="));
const faultSet = faultArg ? parseInt(faultArg.split("=")[1], 10) || 0 : 0;
const screenArg = args.find((arg) => arg.startsWith("--screen="));
let screen = null;
if (screenArg) {
  const [width, height] = screenArg.split("=")[1].split("x").map((part) => parseInt(part, 10));
  if (width > 0 && height > 0) screen = { width, height };
}

let color = null;
if (args.includes("--depth-4")) color = 4;
const colorArg = args.find((arg) => arg.startsWith("--color="));
if (colorArg) {
  const value = parseInt(colorArg.split("=")[1], 10);
  if (value !== 4 && value !== 8) {
    console.error("--color must be 4 or 8");
    process.exit(2);
  }
  color = value;
}

const noRealtime = args.includes("--no-realtime");
const scenario = args.find((arg) => !arg.startsWith("--")) || "all";

try {
  process.exit(runScenario(scenario, strict, faultSet, screen, color, noRealtime) > 0 ? 1 : 0);
} catch (error) {
  console.error(error.message);
  process.exit(2);
}
