import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { after, test } from 'node:test';
import { FERRAMENTAS, projeto, roda } from './apoio.mjs';

const P = projeto(); after(P.limpa); process.env.HOME = P.base; process.env.XDG_DATA_HOME = path.join(P.base, 'dados'); const M = await import('../monitor.mjs'); const F = await import('../fila.mjs'); const E = await import('../estado.mjs');
const LOG = `Godot Engine v4.6.3.stable
SCRIPT ERROR: Invalid access to property or key 'pos' on a base object of type 'Nil'.
          at: _process (res://scripts/bicho.gd:120)
SCRIPT ERROR: Invalid access to property or key 'pos' on a base object of type 'Nil'.
          at: _process (res://scripts/bicho.gd:120)
ERROR: Condition "err" is true. ALSA lib: no card
ERROR: 3 resources still in use at exit.
ERROR: Failed loading resource: res://assets/props/barraca.glb.
   at: _load (core/io/resource_loader.cpp:343)
`;

test('acha o que importa em um registro e ignora o que é desta máquina', () => {
  const r = M.leRegistro(LOG); assert.equal(r.length, 2); assert.equal(r[0].vezes, 2); assert.equal(r[0].grave, true); assert.match(r[0].oque, /em res:\/\/scripts\/bicho\.gd:120/); assert.match(r[1].oque, /barraca\.glb/); assert.deepEqual(M.leRegistro('tudo certo\nmapa aberto: serra em 2.0 s'), []);
});
test('só acusa piora com base em medidas da mesma máquina e com folga', () => {
  const m = (q, o = {}) => ({ mapa: 'serra', nucleos: 4, quadro_ms: q, abrir_s: 2, memoria_mb: 1200, ...o }); const antes = [2.0, 2.2, 1.9, 2.1].map((q) => m(q)); assert.deepEqual(M.piorou(m(2.4), antes), [], 'variação normal'); assert.deepEqual(M.piorou(m(3.5), antes).map((x) => x.nome), ['custo por quadro']); assert.deepEqual(M.piorou(m(9), antes.slice(0, 2)), [], 'poucas medidas'); assert.deepEqual(M.piorou(m(9, { nucleos: 16 }), antes), [], 'outra máquina'); assert.deepEqual(M.piorou(m(9, { mapa: 'savana' }), antes), [], 'outro mapa'); assert.deepEqual(M.piorou(m(2, { memoria_mb: 1600, abrir_s: 7 }), antes).map((x) => x.nome), ['tempo de abrir o mapa', 'memória']); assert.deepEqual(M.piorou(m(null), antes), [], 'não medido não é piora');
});
/** Um PATH só com git e python3: o serviço e a passada rodam sem abrir o jogo. */
function semGodot() {
  const bin = path.join(P.base, 'bin'); if (fs.existsSync(bin)) return bin; fs.mkdirSync(bin); for (const x of ['git', 'python3']) { const a = process.env.PATH.split(':').map((d) => path.join(d, x)).find((f) => fs.existsSync(f)); if (a) fs.symlinkSync(a, path.join(bin, x)); } return bin;
}
test('uma passada sem Godot diz o que não mediu, lê o registro do dono, abre tarefa uma vez só e grava o relatório', async () => {
  const caminho = process.env.PATH; process.env.PATH = semGodot();
  try {
    P.poe('equipe/estado/registros/godot.log', LOG); const R = await M.passa({}); assert.ok(R.problemas.some((p) => p.titulo.includes('Godot não está instalado'))); assert.equal(R.testes, null, 'teste que não rodou não vira aprovado'); assert.deepEqual(R.desempenho, []); assert.equal(R.registros, 1); const t = F.todas().filter((x) => x.titulo.includes('Invalid access')); assert.equal(t.length, 1); assert.equal(t[0].prioridade, 'ALTA'); assert.equal(t[0].origem, 'monitor'); assert.equal(t[0].agente, 'codigo');
    const n = F.todas().length; const R2 = await M.passa({}); assert.equal(R2.registros, 0, 'registro já lido não conta de novo'); assert.equal(F.todas().length, n, 'problema repetido não abre outra tarefa'); assert.equal(E.coleta().monitor.quando, R2.quando); assert.ok(fs.readdirSync(path.join(P.raiz, 'equipe/relatorios')).some((f) => /^vigia_.*\.md$/.test(f))); assert.ok(R.integracoes.every((i) => i.ok !== true), 'nada é dado como funcionando sem resposta'); assert.match(E.textoStatus(), /Monitor: última passada/);
  } finally { process.env.PATH = caminho; }
});
test('o serviço roda sozinho, não abre dois e para quando mandam', async () => {
  const env = { ...process.env, PATH: semGodot() }; const p = spawn(process.execPath, [path.join(FERRAMENTAS, 'monitor.mjs'), 'servico', '--cada', '60'], { env, stdio: ['ignore', 'pipe', 'pipe'] }); let saida = ''; for (const c of [p.stdout, p.stderr]) c.on('data', (d) => { saida += d; });
  const fim = new Promise((r) => p.on('close', r)); const limite = setTimeout(() => p.kill('SIGKILL'), 40000);
  try {
    while (!/problema\(s\)/.test(saida) && p.exitCode === null) await new Promise((r) => setTimeout(r, 100)); assert.match(saida, /problema\(s\)/, 'a primeira passada termina'); assert.match(roda('monitor.mjs', ['situacao'], { env }).stdout, /serviço rodando desde .*a cada 60 minutos/);
    const dois = roda('monitor.mjs', ['servico'], { env }); assert.equal(dois.status, 1); assert.match(dois.stdout, /já está rodando/); assert.match(roda('monitor.mjs', ['parar'], { env }).stdout, /parado/); await fim; assert.match(roda('monitor.mjs', ['situacao'], { env }).stdout, /serviço parado/); assert.match(roda('monitor.mjs', ['parar'], { env }).stdout, /não está rodando/);
  } finally { clearTimeout(limite); if (p.exitCode === null) p.kill('SIGKILL'); }
});
