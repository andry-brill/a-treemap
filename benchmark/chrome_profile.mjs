// node benchmark/chrome_profile.mjs <profile build directory> <output directory>
import { spawn } from "node:child_process";
import { createServer } from "node:http";
import {
  mkdir,
  mkdtemp,
  readFile,
  writeFile,
  rm,
  realpath,
} from "node:fs/promises";
import { tmpdir, cpus, release } from "node:os";
import path from "node:path";
import { gzipSync } from "node:zlib";
import { once } from "node:events";

const [buildArg, outputArg] = process.argv.slice(2);
if (!buildArg || !outputArg)
  throw Error("Expected a Flutter profile build and output directory");
const build = await realpath(buildArg);
await mkdir(outputArg, { recursive: true });
const userDir = await mkdtemp(path.join(tmpdir(), "treemap-chrome-"));
const types = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".mjs": "text/javascript",
  ".wasm": "application/wasm",
  ".json": "application/json",
  ".ttf": "font/ttf",
};
const server = createServer(async (request, response) => {
  try {
    const name = decodeURIComponent(
      new URL(request.url, "http://localhost").pathname,
    );
    const file = path.resolve(
      build,
      "." + (name === "/" ? "/index.html" : name),
    );
    if (!file.startsWith(build + path.sep)) {
      response.writeHead(403).end();
      return;
    }
    response.setHeader(
      "Content-Type",
      types[path.extname(file)] ?? "application/octet-stream",
    );
    response.end(await readFile(file));
  } catch {
    response.writeHead(404).end();
  }
});
server.listen(0, "127.0.0.1");
await once(server, "listening");
const url = "http://127.0.0.1:" + server.address().port;
const executable =
  process.env.CHROME_EXECUTABLE ||
  path.join(
    process.env.PROGRAMFILES,
    "Google",
    "Chrome",
    "Application",
    "chrome.exe",
  );
const refreshHz = 60;
const chrome = spawn(
  executable,
  [
    "--headless=new",
    "--fake-vsync-rate=" + refreshHz,
    "--disable-background-timer-throttling",
    "--disable-renderer-backgrounding",
    "--no-first-run",
    "--no-default-browser-check",
    "--remote-debugging-port=0",
    "--user-data-dir=" + userDir,
    "--window-size=1100,800",
    url,
  ],
  { windowsHide: true, stdio: "ignore" },
);
const exited = once(chrome, "exit");
const delay = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
let socket;
try {
  let tab, version;
  for (let i = 0; i < 150 && !tab; i++) {
    try {
      const port = (
        await readFile(path.join(userDir, "DevToolsActivePort"), "utf8")
      ).split("\n")[0];
      const base = "http://127.0.0.1:" + port.trim();
      version = await (await fetch(base + "/json/version")).json();
      tab = (await (await fetch(base + "/json/list")).json()).find(
        (t) => t.type === "page" && t.url.startsWith(url),
      );
    } catch {}
    if (!tab) await delay(200);
  }
  if (!tab) throw Error("Chrome profile target did not start");
  socket = new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise((ok, fail) => {
    socket.onopen = ok;
    socket.onerror = fail;
  });
  const pending = new Map();
  let seq = 0,
    complete;
  socket.onmessage = ({ data }) => {
    const msg = JSON.parse(data);
    if (msg.id) {
      const cb = pending.get(msg.id);
      pending.delete(msg.id);
      if (cb)
        msg.error
          ? cb.reject(Error(msg.error.message))
          : cb.resolve(msg.result);
    }
    if (msg.method === "Tracing.tracingComplete") complete?.(msg.params.stream);
  };
  function send(method, params = {}) {
    const id = ++seq;
    return new Promise((resolve, reject) => {
      pending.set(id, { resolve, reject });
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async function evaluate(expression) {
    const res = await send("Runtime.evaluate", {
      expression,
      returnByValue: true,
      awaitPromise: true,
    });
    if (res.exceptionDetails)
      throw Error(
        res.exceptionDetails.exception?.description ??
          res.exceptionDetails.text,
      );
    return res.result.value;
  }
  for (let i = 0; i < 180; i++) {
    if (await evaluate('typeof treemapProfileCommand==="function"')) break;
    if (i === 179) throw Error("Flutter benchmark did not initialize");
    await delay(250);
  }
  await delay(1200);
  const projection = JSON.parse(await evaluate("treemapProfileProjection()"));
  const frames = async (count) =>
    evaluate(
      "(async()=>{const times=[];for(let i=0;i<=" +
        count +
        ";i++) times.push(await new Promise(requestAnimationFrame));return times.slice(1).map((v,i)=>v-times[i]);})()",
    );
  const percentile = (values, p) =>
    [...values].sort((a, b) => a - b)[Math.ceil(values.length * p) - 1];
  const budget = percentile(await frames(120), 0.5);
  // Windows timer pacing can add a millisecond to a requested refresh period.
  const expectedPeriod = 1000 / refreshHz;
  if (Math.abs(budget - expectedPeriod) > expectedPeriod * 0.10) {
    throw Error(
      "Expected " + refreshHz + " Hz in Chrome, measured an idle frame interval of " +
        budget.toFixed(1) + " ms",
    );
  }
  const records = [];
  await send("Tracing.start", {
    categories: "devtools.timeline,blink.user_timing,v8,cc,benchmark,flutter",
    transferMode: "ReturnAsStream",
  });
  for (const labels of ["canvas", "widgets"]) {
    await evaluate("treemapProfileCommand(" + JSON.stringify(labels) + ")");
    await delay(500);
    for (const action of ["hover", "resize", "drill", "reset", "update"]) {
      await evaluate(
        "performance.mark(" + JSON.stringify(labels + "-" + action) + ")",
      );
      const intervals = await evaluate(
        "window.frameSamples=[];window.rafTime=performance.now();requestAnimationFrame(window.recording=function sample(t){if(window.recording!==sample)return;window.frameSamples.push(t-window.rafTime);window.rafTime=t;requestAnimationFrame(sample)});true",
      );
      if (!intervals) throw Error("Frame sampling failed");
      if (action === "hover") {
        for (let i = 0; i < 60; i++) {
          await send("Input.dispatchMouseEvent", {
            type: "mouseMoved",
            x: 10 + ((i * 31) % 600),
            y: 20 + ((i * 23) % 480),
          });
          await frames(1);
        }
      } else {
        await evaluate("treemapProfileCommand(" + JSON.stringify(action) + ")");
        await frames(35);
      }
      const raw = await evaluate(
        "window.recording=false;window.frameSamples.slice(1)",
      );
      records.push({
        labels,
        action,
        samples_ms: raw,
        p50_ms: percentile(raw, 0.5),
        p95_ms: percentile(raw, 0.95),
        over_budget: raw.filter((t) => t > budget + 0.5).length,
      });
    }
  }
  const traceDone = new Promise((resolve) => {
    complete = resolve;
  });
  await send("Tracing.end");
  const handle = await traceDone,
    chunks = [];
  while (true) {
    const block = await send("IO.read", { handle, size: 1024 * 1024 });
    chunks.push(
      Buffer.from(block.data, block.base64Encoded ? "base64" : "utf8"),
    );
    if (block.eof) break;
  }
  await send("IO.close", { handle });
  await writeFile(
    path.join(outputArg, "trace.json.gz"),
    gzipSync(Buffer.concat(chunks)),
  );
  await writeFile(
    path.join(outputArg, "frames.json"),
    JSON.stringify(
      {
        chrome: version.Browser,
        os: release(),
        cpu: cpus()[0].model,
        viewport: await evaluate("[innerWidth,innerHeight,devicePixelRatio]"),
        requested_refresh_hz: refreshHz,
        refresh_interval_ms: budget,
        projection_us: projection,
        projection_p50_us: percentile(projection, 0.5),
        projection_p95_us: percentile(projection, 0.95),
        records,
      },
      null,
      2,
    ),
  );
} finally {
  socket?.close();
  chrome.kill();
  await exited;
  server.closeAllConnections();
  server.close();
  if (
    path.dirname(await realpath(userDir)) !== (await realpath(tmpdir())) ||
    !path.basename(userDir).startsWith("treemap-chrome-")
  )
    throw Error("Unexpected profile directory");
  await rm(userDir, {
    recursive: true,
    force: true,
    maxRetries: 6,
    retryDelay: 300,
  });
}
