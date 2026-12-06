// HTML 200 alone does not mean React can start. Check actual served imports.
// Usage: node scripts/check-dev.mjs [http://127.0.0.1:5173]
import { build } from "esbuild";

const origin = process.argv[2] ?? "http://127.0.0.1:5173";
const queue = [new URL("/src/main.jsx", origin).href];
const seen = new Set();
const failures = [];
while (queue.length) {
  const batch = [];
  for (const url of queue.splice(0, 16)) {
    if (!seen.has(url)) {
      seen.add(url);
      batch.push(url);
    }
  }
  await Promise.all(batch.map(async (url) => {
    try {
      const response = await fetch(url, { signal: AbortSignal.timeout(20000) });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      if (!response.headers.get("content-type")?.includes("javascript")) {
        throw new Error("Expected JavaScript, not an HTML fallback");
      }
      // Use the existing Vite dependency's parser, not regex: dependency docs
      // contain fake example imports in comments and strings.
      await build({
        stdin: { contents: await response.text(), loader: "js", sourcefile: url },
        bundle: true,
        write: false,
        logLevel: "silent",
        plugins: [{
          name: "collect-imports",
          setup(builder) {
            builder.onResolve({ filter: /.*/ }, ({ path }) => {
              if (/^(\/|\.\.?\/)/.test(path)) {
                const dependency = new URL(path, url).href;
                if (!seen.has(dependency)) queue.push(dependency);
              }
              return { path, external: true };
            });
          },
        }],
      });
    } catch (error) {
      failures.push(`${new URL(url).pathname}: ${error.message}`);
    }
  }));
}
for (const failure of failures) console.error(failure);
console.log(`${seen.size} served modules checked; ${failures.length} failures.`);
process.exitCode = failures.length ? 1 : 0;
