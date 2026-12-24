// Aqui, e só aqui, os testes olham para o projeto de verdade: apenas leitura.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { test } from 'node:test';
import { PROJETO, roda } from './apoio.mjs';

delete process.env.EQUIPE_RAIZ; const A = await import('../auditoria.mjs'); const B = await import('../base.mjs'); const partes = A.audita(); const parte = (n) => partes.find((x) => x.nome === n);

test('agentes: um por função, com tudo o que precisam', () => {
  const g = B.agentes(); assert.ok(g.length >= 13); assert.equal(new Set(g.map((a) => a.nome)).size, g.length); const p = parte('Agentes'); assert.deepEqual(p.erros, []); for (const n of ['coordenador', 'gerente', 'design', 'mapas', 'animais', 'animacao', 'fisica', 'rede', 'dados', 'economia', 'missoes', 'narrativa', 'compatibilidade', 'publicacao', 'caca']) assert.ok(g.some((a) => a.nome === n), n); assert.deepEqual(g.filter((a) => a.ferramentas.includes('Agent')).map((a) => a.nome), ['coordenador'], 'só quem conduz chama outros agentes');
});
test('cada arquivo do jogo tem um dono, e o mais específico ganha', () => { const p = parte('Donos dos arquivos'); assert.deepEqual(p.erros, []); assert.equal(A.donoDe('scripts/fauna.gd'), 'animais'); assert.equal(A.donoDe('tools/testes/mp.gd'), 'rede'); assert.equal(A.donoDe('tools/testes/t4.gd'), 'testes'); assert.equal(A.donoDe('nada/existe.txt'), ''); });
test('os dez comandos pedidos existem e apontam para arquivos que existem', () => { const p = parte('Comandos'); assert.deepEqual(p.erros, []); assert.equal(A.COMANDOS.length, 10); for (const c of A.COMANDOS) assert.ok(fs.existsSync(path.join(PROJETO, '.claude/skills', c, 'SKILL.md')), c); });
test('ganchos configurados chamam o arquivo certo e têm limite de tempo', () => { const p = parte('Ganchos'); assert.deepEqual(p.erros, []); });
test('nada no projeto esconde a conexão do Meshy', () => { const p = parte('Conexões'); assert.deepEqual(p.erros, []); });
test('todo teste que confere algo está em uma lista da bateria', () => { const p = parte('Bateria de testes'); assert.deepEqual(p.erros, []); });
test('o desenho do jogo bate com o projeto', () => { const p = parte('Arquitetura do jogo'); assert.deepEqual(p.erros, []); });
test('os comandos de leitura funcionam no projeto', () => { for (const [f, a, r] of [['estado.mjs', ['status'], /Versão no projeto: \d/], ['estado.mjs', ['equipe'], /\d+ agentes/], ['estado.mjs', ['relatorio'], /## Testes/], ['fila.mjs', ['lista'], /T-\d{4}|nenhuma/], ['fila.mjs', ['proximas'], /./], ['versao.mjs', ['situacao'], /ramo/], ['meshy.mjs', ['lista'], /./], ['monitor.mjs', ['situacao'], /serviço/]]) { const x = roda(f, a); assert.equal(x.status, 0, `${f} ${a}: ${x.stderr}`); assert.match(x.stdout, r, `${f} ${a}`); } });
