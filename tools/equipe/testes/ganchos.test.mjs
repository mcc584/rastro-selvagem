import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { after, test } from 'node:test';
import { FERRAMENTAS, projeto, roda } from './apoio.mjs';

const P = projeto({ comGit: true }); after(P.limpa); const G = await import('../ganchos.mjs'); const F = await import('../fila.mjs'); const R = await import('../resultados.mjs');
const bash = (command, op = {}) => G.antes({ tool_name: 'Bash', tool_input: { command }, cwd: P.raiz, ...op }); const edita = (f, op = {}) => G.antes({ tool_name: 'Edit', tool_input: { file_path: path.join(P.raiz, f), new_string: op.texto ?? 'x' }, cwd: P.raiz, ...op }); const chave = `${'ghp_'}${'a1B2'.repeat(9)}`;

test('separa comandos sem se enganar com aspas e textos', () => {
  assert.deepEqual(G.comandos('cd /x && FOO=1 timeout 30 git push --force; echo "rm -rf /"'), [['cd', '/x'], ['git', 'push', '--force'], ['echo', 'rm -rf /']]); assert.deepEqual(G.comandos("cat > a.txt <<'E'\nrm -rf /\nE\nls"), [['cat', '>', 'a.txt'], ['ls']]);
});
test('segura o que apaga projeto, histórico ou trabalho sem cópia', () => {
  for (const c of ['rm -rf scripts', `rm -r "${P.raiz}"`, 'rm -fr .', 'cd /tmp; rm -rf ' + path.join(P.raiz, 'assets'), 'git push --force origin main', 'git push -f', 'git push origin +main', 'git push origin --delete estavel', 'git push origin :main', 'git branch -D main', 'git tag -d v1.0.0', 'git filter-branch', 'git clean -fdx', 'git clean -d --force -X', 'git stash drop', 'rm -rf equipe/copias']) assert.ok(bash(c), `devia segurar: ${c}`);
  P.poe('scripts/hud.gd', 'mudança sem guardar\n'); for (const c of ['git reset --hard', 'git checkout .', 'git clean -fd', 'git restore .']) assert.ok(bash(c), `devia segurar: ${c}`); roda('versao.mjs', ['ponto', 'guardado']); assert.equal(bash('git reset --hard'), '', 'depois de guardar, pode');
});
test('deixa passar o trabalho normal', () => { for (const c of ['ls -la', 'rm -rf .godot/imported', 'rm -rf build/envio', 'rm -rf /tmp/qualquer', 'rm scripts/hud.gd.novo', 'git status', 'git commit -m "git push --force no texto"', 'git push origin main', 'echo "rm -rf scripts"', 'tools/testes/rodar.sh rapido', 'git reset --soft HEAD~1', 'git clean -ndx', 'git stash pop', '', 'if [ -f x ]; then echo $(ls); fi']) assert.equal(bash(c), '', `não devia segurar: ${c}`); });
test('mudança do jogo só vai para main com portão aprovado', () => {
  P.poe('scripts/hud.gd', 'extends Node\n#novo\n'); P.git('add', '-A'); P.git('commit', '-qm', 'jogo'); assert.match(bash('git push origin main'), /sem portão aprovado/); assert.match(bash('git push'), /sem portão/); P.poe('equipe/estado/r.txt', 'PASSOU t1 serra (1 certos, 0 errados, 1.0 s, 1 s)\n'); R.registra(path.join(P.raiz, 'equipe/estado/r.txt'), 'tudo', { portao: 'x' }); assert.equal(bash('git push origin main'), '');
});
test('chave de acesso não entra em comando nem em arquivo', () => { assert.match(bash(`curl -H "x: ${chave}" https://exemplo`), /chave de acesso/); assert.match(edita('README.md', { texto: `token ${chave}` }), /chave de acesso/); });
test('arquivo reservado por outra tarefa não é mexido; a própria tarefa mexe', () => {
  const t = F.nova({ titulo: 'Mensagem da rede', reserva: ['scripts/rede.gd'], agente: 'rede' }).tarefa; F.comecar(t.id, 'rede'); assert.match(edita('scripts/rede.gd', { agent_type: 'bugs', agent_id: 'b1' }), new RegExp(`reservado para ${t.id}`)); assert.equal(edita('scripts/rede.gd', { agent_type: 'rede', agent_id: 'r1' }), ''); assert.equal(edita('scripts/hud.gd', { agent_type: 'bugs', agent_id: 'b1' }), ''); assert.match(edita(`equipe/tarefas/${t.id}.json`), /fila só muda/); assert.match(edita('.git/config'), /gerado/); assert.equal(G.antes({ tool_name: 'Write', tool_input: { file_path: '/tmp/fora.txt', content: 'x' }, cwd: P.raiz }), '');
  P.poe('scripts/rede.gd', 'extends Node\n'); G.depois({ tool_input: { file_path: path.join(P.raiz, 'scripts/rede.gd') }, agent_type: 'rede', agent_id: 'r1' }); assert.deepEqual(F.le(t.id).arquivos, ['scripts/rede.gd']); assert.equal(F.le(t.id).agente_id, 'r1');
  const fim = (op = {}) => G.fim({ agent_type: 'rede', agent_id: 'r1', ...op }); assert.match(fim(), new RegExp(`${t.id} ainda está EM EXECUÇÃO`)); assert.equal(fim({ stop_hook_active: true }), '', 'só segura uma vez'); F.entregar(t.id, { resultado: 'feito' }); assert.equal(fim(), ''); assert.equal(G.fim({ agent_type: 'Explore', agent_id: 'z' }), '');
});
test('chegar por um atalho de pasta não contorna a proteção', () => {
  const at = path.join(P.base, 'atalho'); fs.symlinkSync(P.raiz, at); assert.match(G.antes({ tool_name: 'Write', tool_input: { file_path: path.join(at, 'equipe/fila.md'), content: 'x' }, cwd: P.raiz }), /fila só muda/); assert.ok(bash(`rm -rf ${at}/scripts`)); assert.ok(bash('rm -rf scripts', { cwd: at }));
});
test('chamado por um atalho de pasta, o gancho trabalha do mesmo jeito', () => {
  const at = path.join(P.base, 'ferramentas'); fs.symlinkSync(FERRAMENTAS, at); const r = spawnSync(process.execPath, [path.join(at, 'ganchos.mjs'), 'antes'], { encoding: 'utf8', env: process.env, input: JSON.stringify({ tool_name: 'Bash', tool_input: { command: 'rm -rf scripts' }, cwd: P.raiz }) }); assert.match(r.stdout, /"permissionDecision":"deny"/);
});
test('confere o arquivo logo depois de mudar', () => {
  const dep = (f, texto) => { P.poe(f, texto); return G.depois({ tool_input: { file_path: path.join(P.raiz, f) } }); }; assert.match(dep('equipe/a.json', '{'), /não é um JSON/); assert.equal(dep('equipe/a.json', '{}'), ''); assert.match(dep('tools/x.mjs', 'const = 1'), /SyntaxError/); assert.ok(dep('tools/x.sh', 'if then')); assert.equal(dep('tools/x.sh', 'echo oi'), ''); assert.match(dep('scripts/a.gd', 'func a():\n    pass\n'), /só tabulação/);
});
test('como o Claude Code chama: JSON pela entrada, e entrada estragada nunca atrapalha', () => {
  const chama = (ev, e) => roda('ganchos.mjs', [ev], { input: typeof e === 'string' ? e : JSON.stringify(e) }); const r = chama('antes', { tool_name: 'Bash', tool_input: { command: 'rm -rf scripts' }, cwd: P.raiz }); assert.equal(r.status, 0); const h = JSON.parse(r.stdout).hookSpecificOutput; assert.equal(h.permissionDecision, 'deny'); assert.equal(h.hookEventName, 'PreToolUse');
  for (const x of ['', 'isto não é json', '{}', '[]', 'null']) for (const ev of ['antes', 'depois', 'testes', 'fim']) { const y = chama(ev, x); assert.equal(y.status, 0, `${ev} ${x}`); assert.equal(y.stdout, '', `${ev} ${x}`); } const i = chama('inicio', { source: 'startup' }); assert.match(i.stdout, /11 agentes/); assert.match(i.stdout, /Último portão: aprovado/);
});

test('só quem roda a bateria recebe o resultado dela', () => {
  const q = G.bateriaRodada;
  for (const c of ['cat tools/testes/rodar.sh', 'grep -n "rodar.sh" CLAUDE.md', 'sed -n 1,9p equipe/portao.sh', 'git diff tools/testes/rodar.sh', 'cp equipe/portao.sh /tmp/x', 'ls -la tools/testes/rodar.sh; wc -l equipe/portao.sh', '']) assert.equal(q(c), null, `só lê: ${c}`);
  assert.deepEqual(q('tools/testes/rodar.sh rapido'), { portao: false, nivel: 'rapido' }); assert.deepEqual(q('cd /x && N=2 SAIDA=/tmp/a tools/testes/rodar.sh t8 t9 2>&1 | tail -3'), { portao: false, nivel: 't8+t9' });
  assert.deepEqual(q('timeout 200 tools/testes/rodar.sh'), { portao: false, nivel: 'rapido' }); assert.deepEqual(q('for t in t1 t2; do tools/testes/rodar.sh $t; done'), { portao: false, nivel: '' }); assert.deepEqual(q('equipe/portao.sh tudo "o que mudou"'), { portao: true, nivel: 'tudo' });
  const arq = path.join(P.raiz, 'resumo_gancho.txt'); fs.writeFileSync(arq, 'PASSOU t8 serra (39 certos, 0 errados, 3 s)\n'); R.registra(arq, 't8', { semTarefa: true }); const diz = (command) => G.testes({ tool_name: 'Bash', tool_input: { command }, cwd: P.raiz });
  assert.match(diz('tools/testes/rodar.sh t8'), /1 passaram, nenhum falhou/); assert.equal(diz('cat tools/testes/rodar.sh'), ''); assert.equal(diz('tools/testes/rodar.sh t9'), '', 'o resultado é de outro teste'); assert.equal(diz('equipe/portao.sh tudo "x"'), '', 'o resultado não é do portão');
});
