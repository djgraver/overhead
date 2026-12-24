// Some hosts will not serve Godot's .pck file, only pages, scripts, pictures and text. This turns the browser version in build/web
// into one they will: the game's data becomes lines of text in game.json, which the page puts back together.
//   node tools/page.mjs        writes build/page
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'build'), from = path.join(root, 'web'), to = path.join(root, 'page');
const LINE = 48 * 1024; // divides by three, so every line stands on its own
fs.mkdirSync(to, { recursive: true });
for (const f of ['index.js', 'index.wasm', 'index.png', 'index.audio.worklet.js', 'index.audio.position.worklet.js']) fs.copyFileSync(path.join(from, f), path.join(to, f));
const data = fs.readFileSync(path.join(from, 'index.pck')), lines = [];
for (let i = 0; i < data.length; i += LINE) lines.push(JSON.stringify(data.subarray(i, i + LINE).toString('base64')));
fs.writeFileSync(path.join(to, 'game.json'), `[\n${lines.join(',\n')}\n]\n`);
const page = fs.readFileSync(path.join(from, 'index.html'), 'utf8'), told = page.replace("const DATA = '';", "const DATA = 'game.json';");
if (told === page) throw new Error('web/page.html has changed: DATA was not found');
fs.writeFileSync(path.join(to, 'index.html'), told);
