import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { after, test } from 'node:test';
import { FERRAMENTAS, projeto, roda } from './apoio.mjs';

const P = projeto(); after(P.limpa); const F = await import('../fila.mjs'); const recusa = (f, texto) => assert.throws(f, (e) => e instanceof F.Recusa && e.message.includes(texto), `devia recusar com "${texto}"`);

test('uma tarefa passa por todos os estados e só conclui com prova', () => {
  const t = F.nova({ titulo: 'Consertar mensagem da rede', prioridade: 'alta', reserva: ['scripts/rede.gd'] }).tarefa; assert.equal(t.id, 'T-0001'); assert.equal(t.status, 'PENDENTE'); assert.equal(t.prioridade, 'ALTA');
  recusa(() => F.aprovar(t.id, {}), 'nenhum teste'); recusa(() => F.comecar(t.id), 'diga quem faz'); F.analisar(t.id); F.comecar(t.id, 'rede'); recusa(() => F.entregar(t.id, {}), 'resultado');
  F.entregar(t.id, { resultado: 'valida o pacote', arquivos: ['scripts/rede.gd'] }); F.testar(t.id); recusa(() => F.aprovar(t.id, {}), 'nenhum teste aprovado'); F.recusar(t.id, { motivo: 'falhou na savana', testes: ['t7: 2 erradas'] });
  assert.equal(F.le(t.id).status, 'EM EXECUÇÃO'); assert.equal(F.le(t.id).recusas, 1); F.entregar(t.id, { resultado: 'valida o pacote inteiro' }); F.testar(t.id); F.aprovar(t.id, { testes: ['t7: 40 certas'] });
  const f = F.le(t.id); assert.equal(f.status, 'CONCLUÍDA'); assert.deepEqual(f.arquivos, ['scripts/rede.gd']); assert.deepEqual(f.testes.map((x) => x.ok), [false, true]); assert.ok(f.historico.length >= 7); recusa(() => F.comecar(t.id, 'rede'), 'dali não vai'); assert.match(P.le('equipe/fila.md'), /T-0001.*valida o pacote inteiro/);
});
test('não repete tarefa: mesma chave soma, título parecido é recusado', () => {
  const a = F.nova({ titulo: 'Teste t4 na serra falhou', chave: 'teste:t4:serra', origem: 'monitor' }); const b = F.nova({ titulo: 'outro texto', chave: 'teste:t4:serra', origem: 'monitor', descricao: 'de novo' }); assert.equal(b.repetida, true); assert.equal(b.tarefa.id, a.tarefa.id); assert.equal(b.tarefa.vezes, 2);
  F.nova({ titulo: 'Barco para atravessar o rio grande' }); recusa(() => F.nova({ titulo: 'Barco para atravessar rio grande' }), 'parecida'); assert.equal(F.nova({ titulo: 'Barco para atravessar rio grande', mesmoAssim: true }).repetida, false);
  F.falhou(a.tarefa.id, { motivo: 'sorteio do teste' }); assert.equal(F.nova({ titulo: 'Teste t4 na serra falhou', chave: 'teste:t4:serra' }).repetida, false, 'depois de encerrada, o defeito pode voltar como tarefa nova');
});
test('dois agentes não pegam o mesmo arquivo, e dependência espera', () => {
  const a = F.nova({ titulo: 'Luz do entardecer', reserva: ['shaders/'], agente: 'mundo' }).tarefa; const b = F.nova({ titulo: 'Água mais clara', reserva: ['shaders/agua.gdshader'], agente: 'mundo' }).tarefa; const c = F.nova({ titulo: 'Medir a imagem nova', depende: [a.id], agente: 'testes' }).tarefa;
  F.comecar(a.id, 'mundo'); recusa(() => F.comecar(b.id, 'mundo'), 'mexe em arquivo que está com'); recusa(() => F.comecar(c.id, 'testes'), 'terminar'); recusa(() => F.nova({ titulo: 'Fora', reserva: ['../fora.txt'] }), 'fora do projeto'); recusa(() => F.nova({ titulo: 'Sem dependência certa', depende: ['T-9999'] }), 'não existe'); recusa(() => F.nova({ titulo: 'Agente que não há', agente: 'fulano' }), 'não existe o agente');
  const p = F.proximas(9); assert.ok(!p.escolhidas.some((t) => [b.id, c.id].includes(t.id))); assert.ok(p.esperando.some((x) => x.t.id === b.id && x.porque.includes(a.id))); F.entregar(a.id, { resultado: 'feito', testes: ['foto: certa'] }); F.testar(a.id); F.aprovar(a.id, {}); assert.equal(F.comecar(b.id, 'mundo').status, 'EM EXECUÇÃO'); assert.equal(F.comecar(c.id, 'testes').status, 'EM EXECUÇÃO');
});
test('cada agente faz uma tarefa por vez', () => {
  const [a, b] = ['Passo do búfalo cansado', 'Queda do cervo na ladeira'].map((titulo) => F.nova({ titulo, agente: 'animacao', prioridade: 'crítica' }).tarefa); let p = F.proximas(9); assert.ok(p.escolhidas.some((t) => t.id === a.id)); assert.match(p.esperando.find((x) => x.t.id === b.id).porque, new RegExp(`espera ${a.id}, do mesmo agente`));
  F.comecar(a.id, 'animacao'); p = F.proximas(9); assert.ok(p.esperando.some((x) => x.t.id === b.id && x.porque.includes(a.id)), 'enquanto a primeira está em andamento, a segunda espera'); F.entregar(a.id, { resultado: 'feito', testes: ['foto: certa'] }); F.testar(a.id); F.aprovar(a.id, {}); assert.ok(F.proximas(9).escolhidas.some((t) => t.id === b.id));
});
test('tarefa interrompida volta para a fila com o que já foi feito', () => {
  const t = F.nova({ titulo: 'Trabalho que para no meio', agente: 'bugs' }).tarefa; F.comecar(t.id, 'bugs'); F.pulso(t.id, ['scripts/hud.gd'], 'agente-1'); assert.deepEqual(F.recuperar(45).map((x) => x.id), [], 'com sinal recente, não mexe');
  const j = JSON.parse(P.le(`equipe/tarefas/${t.id}.json`)); j.pulso = '2026-01-01T00:00:00Z'; P.poe(`equipe/tarefas/${t.id}.json`, JSON.stringify(j)); assert.deepEqual(F.recuperar(45).map((x) => x.id), [t.id]); const v = F.le(t.id); assert.equal(v.status, 'PENDENTE'); assert.equal(v.agente_id, null); assert.match(v.historico.at(-1).oque, /interrompida.*scripts\/hud\.gd/);
});
test('conferir acusa fila estragada', () => {
  assert.deepEqual(F.conferir(), []); assert.deepEqual(F.conferir([{ id: 'T-9', titulo: 'x', status: 'EM EXECUÇÃO', prioridade: 'ALTA', agente: 'principal', depende: [], reserva: [], testes: [], chave: 'x' }]), [], 'a conversa principal também pode fazer uma tarefa'); const b = { id: 'T-1', titulo: 'x', status: 'PENDENTE', prioridade: 'ALTA', agente: 'fulano', depende: ['T-2'], reserva: [], testes: [], chave: 'x' }; const e = F.conferir([b, { ...b, id: 'T-2', depende: ['T-1'], agente: '', status: 'CONCLUÍDA' }, { ...b, id: 'T-3', depende: [], agente: '' }]).join('\n'); for (const x of ['agente "fulano" não existe', 'concluída sem teste', 'dependência em círculo', 'repetida de T-1']) assert.ok(e.includes(x), x);
});
test('vinte processos ao mesmo tempo: nenhuma tarefa se perde', async () => {
  const antes = F.todas().length; const um = (i) => new Promise((r) => { const p = spawn(process.execPath, [path.join(FERRAMENTAS, 'fila.mjs'), 'nova', `Tarefa simultânea ${i} ${'abcdefghijklmnopqrst'[i].repeat(5)}`, '--mesmo-assim'], { env: process.env }); let s = ''; p.stdout.on('data', (d) => { s += d; }); p.stderr.on('data', (d) => { s += d; }); p.on('close', (c) => r([c, s])); });
  const r = await Promise.all(Array.from({ length: 20 }, (_, i) => um(i))); assert.deepEqual(r.filter(([c]) => c !== 0), []); const T = F.todas(); assert.equal(T.length, antes + 20); assert.equal(new Set(T.map((t) => t.id)).size, T.length);
});
test('pela linha de comando, recusa sai com código 1 e explica', () => { const r = roda('fila.mjs', ['ver', 'T-9999']); assert.equal(r.status, 1); assert.match(r.stderr, /recusado: não existe a tarefa/); const l = roda('fila.mjs', ['lista', '--json']); assert.equal(l.status, 0); assert.ok(Array.isArray(JSON.parse(l.stdout))); });
