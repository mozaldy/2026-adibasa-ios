// Run with Bun after Scripts/build-cafe-rig.py: bun Scripts/verify-cafe-rig.ts [--out folder]
// Exercises wulan_cafe.riv in the official Rive WASM runtime that ships with OpenRive.
// --out also writes café composites with the glass and straw from docs/learning/cafe.template.html.
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";

const project = resolve(import.meta.dir, "..");
const openrive = resolve(process.env.OPENRIVE_ROOT ?? `${process.env.HOME}/projects/OpenRive`);
const runtime = resolve(openrive, "node_modules/@rive-app/canvas-advanced");
const out = process.argv.includes("--out") ? resolve(process.argv[process.argv.indexOf("--out") + 1]) : null;
const { Path2D, ImageData, createCanvas } = await import(`${openrive}/node_modules/@napi-rs/canvas/index.js`);
Object.assign(globalThis, { Path2D, ImageData });
const { default: initRive } = await import(`${runtime}/canvas_advanced.mjs`);
const rive = await initRive({ wasmBinary: Uint8Array.from(readFileSync(`${runtime}/rive.wasm`)).buffer });

const STRAW = { x: 219, y: 229 };
const FPS = 60;
const canvas = createCanvas(512, 512);
const context = canvas.getContext("2d");
const renderer = rive.makeRenderer(canvas);
const cleanup: (() => void)[] = [];

async function rig(name: string) {
  const file = await rive.load(readFileSync(resolve(project, "adibasa/Resources/Rive", name)), undefined, false);
  const board = file.artboardByName("Wulan");
  const machine = new rive.StateMachineInstance(board.stateMachineByName("ChatStateMachine"), board);
  const inputs: Record<string, any> = {};
  for (let i = 0; i < machine.inputCount(); i++) {
    const input = machine.input(i);
    inputs[input.name] = input.type === rive.SMIInput.bool ? input.asBool() : input.asNumber();
  }
  cleanup.push(() => { machine.delete(); board.delete(); file.unref(); });
  const states = new Map<string, string>();
  const step = (frames = 1) => {
    for (let i = 0; i < frames; i++) {
      machine.advanceAndApply(1 / FPS);
      for (let j = 0; j < machine.stateChangedCount(); j++) {
        const state = machine.stateChangedNameByIndex(j);
        const layer = state.startsWith("sip_") ? "sip" : state.startsWith("expr_") ? "expression"
          : state === "auto_blink" ? "blink" : "pose";
        states.set(layer, state);
      }
    }
  };
  const pixels = () => {
    renderer.beginFrame();
    renderer.save();
    board.draw(renderer);
    renderer.restore();
    rive.resolveAnimationFrame();
    return context.getImageData(0, 0, 512, 512).data as Uint8ClampedArray;
  };
  const world = (node: string) => {
    const m = board.node(node).worldTransform();
    const point = { x: m.tx, y: m.ty, angle: Math.atan2(m.xy, m.xx) };
    m.delete();
    return point;
  };
  return { board, machine, inputs, step, pixels, world, states, names: Array.from({ length: machine.inputCount() }, (_, i) => machine.input(i).name) };
}

const cafe = await rig("wulan_cafe.riv");
const app = await rig("wulan.riv");
const distance = (a: { x: number; y: number }, b: { x: number; y: number }) => Math.hypot(a.x - b.x, a.y - b.y);
const report: string[] = [];

try {
  // Interface: the app rig's inputs in order, plus isSipping.
  assert.equal(cafe.board.width, 512);
  assert.equal(cafe.board.height, 512);
  assert.deepEqual(cafe.names, [...app.names, "isSipping"]);
  assert.equal(cafe.inputs.isSipping.value, false);
  report.push(`Inputs: ${cafe.names.join(", ")}`);

  // With isSipping false the café rig draws exactly like the shipping rig.
  let compared = 0;
  for (const [listening, thinking, talking] of [[0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1], [1, 1, 1]]) {
    for (const emotion of [0, 1, 2, 3, 4]) {
      for (const r of [cafe, app]) {
        r.inputs.isListening.value = !!listening;
        r.inputs.isThinking.value = !!thinking;
        r.inputs.isTalking.value = !!talking;
        r.inputs.emotion.value = emotion;
        r.step(37);
      }
      const a = cafe.pixels().slice();
      const b = app.pixels();
      let differing = 0;
      for (let i = 0; i < a.length; i++) if (Math.abs(a[i] - b[i]) > 2) differing++;
      assert(differing < 40, `isSipping false differs from wulan.riv (${listening}${thinking}${talking} e${emotion}): ${differing}`);
      compared++;
    }
  }
  for (const r of [cafe, app]) {
    r.inputs.isListening.value = r.inputs.isThinking.value = r.inputs.isTalking.value = false;
    r.inputs.emotion.value = 0;
    r.step(60);
  }
  report.push(`isSipping false matches wulan.riv pixel for pixel in ${compared} pose and emotion combinations.`);

  // Sip in. Track the pursed lips over the 0.5 s blend and a full breathing cycle.
  const rest = cafe.world("Sip");
  cafe.inputs.isSipping.value = true;
  const path: { x: number; y: number }[] = [];
  for (let f = 0; f < 30; f++) { cafe.step(); app.step(); path.push(cafe.world("Sip")); }
  assert.equal(cafe.states.get("sip"), "sip_hold");
  const half = distance(path[14], STRAW) / distance(rest, STRAW);
  let worst = 0, mean = 0, samples = 0;
  const box = { x0: 1e9, x1: -1e9, y0: 1e9, y1: -1e9 };
  for (let f = 0; f < 216; f++) {
    cafe.step(); app.step();
    const p = cafe.world("Sip");
    const d = distance(p, STRAW);
    box.x0 = Math.min(box.x0, p.x); box.x1 = Math.max(box.x1, p.x);
    box.y0 = Math.min(box.y0, p.y); box.y1 = Math.max(box.y1, p.y);
    worst = Math.max(worst, d);
    mean += d; samples++;
  }
  mean /= samples;
  report.push(`Lips at rest (${rest.x.toFixed(1)}, ${rest.y.toFixed(1)}); after 0.5 s (${path[29].x.toFixed(1)}, ${path[29].y.toFixed(1)}).`);
  report.push(`Halfway through the blend ${(100 * (1 - half)).toFixed(0)}% of the distance is covered (cubic ease in and out).`);
  report.push(`While held, lips stay ${mean.toFixed(1)} px from the straw tip on average, ${worst.toFixed(1)} px at most, through breathing and glances. Range x ${box.x0.toFixed(1)}–${box.x1.toFixed(1)}, y ${box.y0.toFixed(1)}–${box.y1.toFixed(1)}.`);
  assert(distance(path[29], STRAW) < 3.5, "Lips miss the straw when the blend ends");
  assert(worst < 3.5, "Lips drift off the straw while holding");

  // Release returns to the unchanged rig. wulan.riv has advanced in lockstep the whole time.
  cafe.inputs.isSipping.value = false;
  let jump = 0, previous = cafe.world("Sip");
  for (let f = 0; f < 30; f++) {
    cafe.step(); app.step();
    const p = cafe.world("Sip");
    jump = Math.max(jump, distance(p, previous));
    previous = p;
  }
  cafe.step(); app.step();
  assert.equal(cafe.states.get("sip"), "sip_rest");
  const back = cafe.pixels().slice();
  const ref = app.pixels();
  let residue = 0;
  for (let i = 0; i < back.length; i++) if (Math.abs(back[i] - ref[i]) > 2) residue++;
  report.push(`0.5 s after release the frame matches wulan.riv at the same clock (${residue} differing channel values). Largest single-frame lip move during release ${jump.toFixed(2)} px.`);
  assert(residue < 40, "Release leaves a residual pose");

  // Reverse mid-blend both ways. The lips must never pop.
  let pop = 0;
  previous = cafe.world("Sip");
  for (const [value, frames] of [[true, 12], [false, 7], [true, 20], [false, 40]] as const) {
    cafe.inputs.isSipping.value = value;
    for (let f = 0; f < frames; f++) {
      cafe.step();
      const p = cafe.world("Sip");
      pop = Math.max(pop, distance(p, previous));
      previous = p;
    }
  }
  report.push(`Reversing at 0.2 s and 0.12 s: largest single-frame move ${pop.toFixed(2)} px (a full blend moves ${distance(rest, STRAW).toFixed(0)} px over 30 frames).`);
  assert(pop < 2.5, "Reversing the sip pops");

  // Exact CafeSceneView.swift sequence:
  // isSipping true 0.38–1.82s (neutral), liquid falls 0.98–1.76s, back false then happy + talking at 2.47–3.23s.
  const scene = await rig("wulan_cafe.riv");
  let liquidWorst = 0, liquidSum = 0, liquidSamples = 0;
  let landedDist = 0;
  for (let f = 0; f <= 214; f++) {
    if (f === 23) scene.inputs.isSipping.value = true;           // 0.38s
    if (f === 109) scene.inputs.isSipping.value = false;         // 1.82s
    if (f === 148) {                                             // 2.47s
      scene.inputs.emotion.value = 1;
      scene.inputs.isTalking.value = true;
    }
    if (f === 194) scene.inputs.isTalking.value = false;         // 3.23s
    scene.step();
    if (f === 53) {                                              // 0.88s (blend ends)
      assert.deepEqual([scene.states.get("pose"), scene.states.get("expression"), scene.states.get("sip")], ["idle", "expr_neutral", "sip_hold"]);
      landedDist = distance(scene.world("Sip"), STRAW);
      assert(landedDist < 3.5, `CafeSceneView landing misses straw: ${landedDist.toFixed(2)} px`);
    }
    if (f >= 59 && f <= 106) {                                   // 0.98–1.76s (liquid falls)
      const d = distance(scene.world("Sip"), STRAW);
      liquidWorst = Math.max(liquidWorst, d);
      liquidSum += d;
      liquidSamples++;
    }
    if (f === 139) {                                             // 2.32s (restored before 2.47s talk)
      assert.deepEqual([scene.states.get("pose"), scene.states.get("expression"), scene.states.get("sip")], ["idle", "expr_neutral", "sip_rest"]);
    }
    if (f === 180) {                                             // 3.00s (mid-talk)
      assert.deepEqual([scene.states.get("pose"), scene.states.get("expression"), scene.states.get("sip")], ["talking", "expr_happy", "sip_rest"]);
    }
  }
  assert.deepEqual([scene.states.get("pose"), scene.states.get("expression"), scene.states.get("sip")], ["idle", "expr_happy", "sip_rest"]);
  assert(liquidWorst < 3.5, `Lips drift during 0.98–1.76s liquid drop: ${liquidWorst.toFixed(2)} px`);
  report.push(`CafeSceneView timeline: lands ${landedDist.toFixed(2)} px from straw at 0.88 s; stays ${(liquidSum / liquidSamples).toFixed(2)} px mean / ${liquidWorst.toFixed(2)} px max across 0.98–1.76 s liquid fall; restores by 2.32 s then enters talking + expr_happy at 2.47 s.`);

  // Mid-sip replay (0.38s pause while releasing before sipping again) and static RiveRigView 0.6s settle.
  const replay = await rig("wulan_cafe.riv");
  replay.inputs.isSipping.value = true;
  replay.step(40);
  replay.inputs.isSipping.value = false;
  let replayPop = 0, replayPrev = replay.world("Sip");
  for (let f = 0; f < 23; f++) {                                 // 0.38s mid-release
    replay.step();
    const p = replay.world("Sip");
    replayPop = Math.max(replayPop, distance(p, replayPrev));
    replayPrev = p;
  }
  replay.inputs.isSipping.value = true;
  for (let f = 0; f < 30; f++) {                                 // 0.50s re-sip
    replay.step();
    const p = replay.world("Sip");
    replayPop = Math.max(replayPop, distance(p, replayPrev));
    replayPrev = p;
  }
  const replayLand = distance(replay.world("Sip"), STRAW);
  assert(replayPop < 2.5, `Mid-sip replay pops: ${replayPop.toFixed(2)} px`);
  assert(replayLand < 3.5, `Mid-sip replay misses straw: ${replayLand.toFixed(2)} px`);
  const settled = await rig("wulan_cafe.riv");
  settled.inputs.isSipping.value = true;
  settled.machine.advanceAndApply(0);
  settled.machine.advanceAndApply(0.6);
  const settleSip = distance(settled.world("Sip"), STRAW);
  assert(settleSip < 3.5, `Static 0.6s settle misses straw: ${settleSip.toFixed(2)} px`);
  settled.inputs.isSipping.value = false;
  settled.inputs.emotion.value = 1;
  settled.machine.advanceAndApply(0);
  settled.machine.advanceAndApply(0.6);
  assert(distance(settled.world("Sip"), rest) < 5, "Static 0.6s settle fails to return to rest");
  report.push(`Mid-sip replay (0.38 s release then re-sip): max step ${replayPop.toFixed(2)} px, lands ${replayLand.toFixed(2)} px from straw. Static 0.6 s settle lands ${settleSip.toFixed(2)} px from straw.`);

  if (out) await composites();
} finally {
  console.log(report.join("\n"));
  renderer.delete();
  for (const free of cleanup) free();
}

async function composites() {
  mkdirSync(out!, { recursive: true });
  const fresh = await rig("wulan_cafe.riv");
  const scale = 1.06;
  const stage = createCanvas(840, 414);
  const g = stage.getContext("2d");
  const ease = (x: number) => (x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x));
  const frame = (label: string, sipProgress = 0) => {
    fresh.pixels();
    g.fillStyle = "#f3cf95";
    g.fillRect(0, 0, 840, 414);
    g.drawImage(canvas, 159, -10, 512 * scale, 512 * scale);
    // Table, glass, animated liquid, straw, rim and lemon from CafeScenery.swift / cafe.template.html.
    g.fillStyle = "#f0b46d";
    g.fill(new Path2D("M0 333H840V414H0Z"));
    g.strokeStyle = "#bf743d";
    g.lineWidth = 4;
    g.stroke(new Path2D("M0 333H840M0 367H840M0 408H840"));
    g.fillStyle = "rgba(253,248,219,0.7)";
    g.strokeStyle = "#814f30";
    g.lineWidth = 4;
    const glass = new Path2D("M279 265H367L358 374Q323 386 288 374Z");
    g.fill(glass); g.stroke(glass);
    const dropY = sipProgress * 43;
    const top = 283 + dropY;
    const left = 285 + sipProgress * 3;
    const right = 646 - left;
    g.fillStyle = "#f59a2a";
    g.fill(new Path2D(`M${left} ${top}H${right}L354 370Q323 379 292 370Z`));
    g.lineCap = "round";
    for (const [color, width] of [["#a44734", 11], ["#fa8058", 6]] as const) {
      g.strokeStyle = color; g.lineWidth = width;
      g.stroke(new Path2D("M313 359L344 251Q345 246 350 245L391 233"));
    }
    g.save();
    g.translate(0, dropY);
    g.fillStyle = "rgba(255,218,84,0.83)";
    g.beginPath(); g.ellipse(323, 284, 38, 6, 0, 0, Math.PI * 2); g.fill();
    g.restore();
    g.strokeStyle = "#fff6d8";
    g.lineWidth = 4;
    g.beginPath(); g.ellipse(323, 265, 44, 6, 0, 0, Math.PI * 2); g.stroke();
    g.fillStyle = "#ffee90";
    g.strokeStyle = "#9aab39";
    g.lineWidth = 5;
    g.beginPath(); g.arc(284, 264, 21, 0, Math.PI * 2); g.fill(); g.stroke();
    writeFileSync(resolve(out!, `${label}.png`), stage.toBuffer("image/png"));
    const zoom = createCanvas(420, 300);
    zoom.getContext("2d").drawImage(stage, 300, 140, 140, 100, 0, 0, 420, 300);
    writeFileSync(resolve(out!, `${label}-zoom.png`), zoom.toBuffer("image/png"));
  };
  const shots: Record<number, string> = {
    0: "0-rest",
    38: "1-sip-0.25s",
    53: "2-sip-0.50s-land",
    59: "3-liquid-start-0.98s",
    82: "4-liquid-mid-1.37s",
    106: "5-liquid-end-1.76s",
    124: "6-release-0.25s",
    139: "7-restored-2.32s",
    160: "8-happy-talking-2.67s",
  };
  for (let f = 0; f <= 160; f++) {
    if (f === 23) fresh.inputs.isSipping.value = true;
    if (f === 109) fresh.inputs.isSipping.value = false;
    if (f === 148) { fresh.inputs.emotion.value = 1; fresh.inputs.isTalking.value = true; }
    fresh.step();
    if (shots[f]) frame(shots[f], ease((f / FPS - 0.98) / 0.78));
  }
}
