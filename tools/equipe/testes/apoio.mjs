// Projeto de mentira em uma pasta temporária: os testes nunca tocam na fila, no histórico nem nos arquivos de verdade.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

export const FERRAMENTAS = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const PROJETO = path.resolve(FERRAMENTAS, '..', '..');
const agente = (n) => `---\nname: ${n}\ndescription: Agente de teste ${n}\ntools: Read, Bash\n---\n\n## Especialidade\nTeste.\n`;

/** Cria a pasta, aponta EQUIPE_RAIZ para ela e, se pedido, faz dela um repositório com um "GitHub" local ao lado. Chame antes de importar as ferramentas. */
export function projeto({ comGit = false } = {}) {
  const base = fs.mkdtempSync(path.join(os.tmpdir(), 'equipe_')); const raiz = path.join(base, 'jogo'); const poe = (f, t) => { fs.mkdirSync(path.dirname(path.join(raiz, f)), { recursive: true }); fs.writeFileSync(path.join(raiz, f), t); };
  for (const n of ['programador', 'testes', 'bugs', 'rede', 'mundo', 'codigo', 'otimizacao', 'gerente', 'publicacao', 'compatibilidade', 'animacao']) poe(`.claude/agents/${n}.md`, agente(n));
  poe('project.godot', 'config/version="1.2.0"\n'); poe('export_presets.cfg', 'application/file_version="1.2.0.0"\napplication/product_version="1.2.0.0"\n'); poe('scripts/rede.gd', 'extends Node\n'); poe('scripts/hud.gd', 'extends Node\n'); poe('.gitignore', 'equipe/estado/\n.godot/\n'); poe('.gitattributes', '* -text\n');
  Object.assign(process.env, { EQUIPE_RAIZ: raiz, GIT_CONFIG_GLOBAL: path.join(base, 'gitconfig'), GIT_CONFIG_SYSTEM: '/dev/null' }); for (const v of ['HTTPS_PROXY', 'https_proxy', 'HTTP_PROXY', 'http_proxy', 'MESHY_API_KEY']) delete process.env[v];
  fs.writeFileSync(path.join(base, 'gitconfig'), '[user]\n\tname = Teste\n\temail = teste@localhost\n[init]\n\tdefaultBranch = main\n'); const git = (...a) => { const r = spawnSync('git', a, { cwd: raiz, encoding: 'utf8' }); if (r.status !== 0) throw new Error(`git ${a.join(' ')}: ${r.stderr}`); return r.stdout.trim(); };
  if (comGit) { git('init', '-q'); spawnSync('git', ['init', '-q', '--bare', path.join(base, 'github.git')]); git('add', '-A'); git('commit', '-qm', 'começo'); git('remote', 'add', 'origin', path.join(base, 'github.git')); git('push', '-q', '-u', 'origin', 'main'); }
  return { base, raiz, poe, le: (f) => fs.readFileSync(path.join(raiz, f), 'utf8'), existe: (f) => fs.existsSync(path.join(raiz, f)), git, limpa: () => fs.rmSync(base, { recursive: true, force: true }) };
}
export const roda = (ferramenta, args = [], op = {}) => spawnSync(process.execPath, [path.join(FERRAMENTAS, ferramenta), ...args], { encoding: 'utf8', env: process.env, timeout: 60000, ...op });

/** Um GLB pequeno e válido: um triângulo repetido até a quantidade pedida. */
export function glb({ triangulos = 2, estraga = false } = {}) {
  const n = triangulos * 3; const pos = Buffer.alloc(n * 12); for (let i = 0; i < n; i++) { pos.writeFloatLE(i % 3 === 1 ? 1 : 0, i * 12); pos.writeFloatLE(i % 3 === 2 ? 1 : 0, i * 12 + 4); pos.writeFloatLE(0, i * 12 + 8); }
  const j = { asset: { version: '2.0' }, scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name: 'coisa' }], meshes: [{ primitives: [{ attributes: { POSITION: 0 }, material: 0 }] }], materials: [{ name: 'm' }], accessors: [{ bufferView: 0, componentType: 5126, count: n, type: 'VEC3', min: [0, 0, 0], max: [1, 1, 0] }], bufferViews: [{ buffer: 0, byteLength: pos.length }], buffers: [{ byteLength: pos.length }] };
  let t = JSON.stringify(j); while (Buffer.byteLength(t) % 4) t += ' '; const tb = Buffer.from(t); const cab = Buffer.alloc(12); const total = 12 + 8 + tb.length + 8 + pos.length; cab.write('glTF', 0); cab.writeUInt32LE(2, 4); cab.writeUInt32LE(total, 8);
  const c = (tipo, d) => { const h = Buffer.alloc(8); h.writeUInt32LE(d.length, 0); h.write(tipo, 4, 'latin1'); return Buffer.concat([h, d]); }; const b = Buffer.concat([cab, c('JSON', tb), c('BIN\0', pos)]); return estraga ? b.subarray(0, b.length - 40) : b;
}
