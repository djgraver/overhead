// Loads files of the browser version, which sits next door, into Node.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const here = path.dirname(fileURLToPath(import.meta.url));

// Node only reads the files as modules beside a package.json that says so, and the browser version has none, so it gets a copy.
export async function browser(...names) {
  const from = path.join(here, '..', '..'), temp = fs.mkdtempSync(path.join(os.tmpdir(), 'overhead-'));
  for (const f of fs.readdirSync(from)) if (f.endsWith('.js')) fs.copyFileSync(path.join(from, f), path.join(temp, f));
  fs.writeFileSync(path.join(temp, 'package.json'), '{"type":"module"}');
  globalThis.self = globalThis;
  globalThis.document = { createElementNS: () => ({ addEventListener() {}, removeEventListener() {}, style: {} }) }; // pictures are not needed
  const modules = [];
  for (const f of names) modules.push(await import(pathToFileURL(path.join(temp, f))));
  fs.rmSync(temp, { recursive: true });
  return modules;
}
