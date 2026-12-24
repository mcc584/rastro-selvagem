import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { after, before, test } from 'node:test';
import { glb, projeto } from './apoio.mjs';

// Um Meshy de mentira, só para o teste, com os mesmos endereços e respostas do cliente oficial. O de verdade nunca é chamado aqui.
const P = projeto(); const pedidos = []; const S = { resposta: null, tarefas: {}, saldo: 100, arquivo: glb({ triangulos: 200 }) }; let M; let GLB; let F; let srv; const pasta = () => path.join(P.raiz, 'equipe/modelos');
before(async () => {
  srv = http.createServer((q, r) => {
    let c = ''; q.on('data', (d) => { c += d; }); q.on('end', () => {
      const j = (n, o) => { r.writeHead(n, { 'content-type': 'application/json' }); r.end(JSON.stringify(o)); }; pedidos.push({ m: q.method, u: q.url, c: c && JSON.parse(c), chave: q.headers.authorization ?? '' }); if (S.resposta) return j(...S.resposta);
      if (q.url === '/openapi/v1/balance') return j(200, { balance: S.saldo }); if (q.url === '/arquivo.glb') { r.writeHead(200); return r.end(S.arquivo); } if (q.method === 'POST') { const id = `t${Object.keys(S.tarefas).length + 1}`; S.tarefas[id] = 0; return j(200, { result: id }); }
      const id = q.url.split('/').pop(); S.tarefas[id] += 1; return j(200, S.tarefas[id] < 2 ? { id, status: 'IN_PROGRESS', progress: 40 } : { id, status: 'SUCCEEDED', progress: 100, expires_at: Date.now() + 1e6, model_urls: { glb: `http://127.0.0.1:${srv.address().port}/arquivo.glb` } });
    });
  }); await new Promise((r) => srv.listen(0, '127.0.0.1', r)); process.env.MESHY_API_HOST = `http://127.0.0.1:${srv.address().port}`; process.env.MESHY_API_KEY = 'chave-do-teste'; M = await import('../meshy.mjs'); GLB = await import('../glb.mjs'); F = await import('../fila.mjs');
});
after(() => { srv.close(); srv.closeAllConnections?.(); P.limpa(); }); const recusa = (f, texto) => assert.rejects(async () => f(), (e) => e.constructor.name === 'Recusa' && e.message.includes(texto), `devia recusar com "${texto}"`);

test('conferência do arquivo .glb', () => {
  const r = GLB.confere(glb({ triangulos: 12 })); assert.equal(r.ok, true); assert.equal(r.triangulos, 12); assert.deepEqual(r.caixa.tamanho, [1, 1, 0]); assert.equal(GLB.confere(Buffer.from('isto não é um modelo de verdade')).ok, false); assert.match(GLB.confere(glb({ estraga: true })).erros.join(), /cortado/); assert.match(GLB.confere(glb({ triangulos: 50 }), { maxTriangulos: 10 }).avisos.join(), /50 triângulos, acima de 10/);
});
test('do pedido até o modelo no jogo, gastando só com autorização', async () => {
  const p = M.prepara({ pedido: 'uma mochila de caçador', descricao: 'Worn canvas hunting backpack', nome: 'Mochila Velha', tipo: 'objeto' }); assert.equal(p.id, 'M-0001'); assert.equal(p.nome, 'mochila_velha'); assert.equal(pedidos.length, 0, 'preparar não fala com o Meshy'); assert.ok(p.prompt.length <= 800);
  await recusa(() => M.envia('M-0001'), 'gasta 5 créditos'); assert.equal(pedidos.length, 0); await M.envia('M-0001', { confirma: true }); const e = pedidos.at(-1); assert.equal(`${e.m} ${e.u}`, 'POST /openapi/v2/text-to-3d'); assert.equal(e.c.mode, 'preview'); assert.equal(e.c.target_polycount, 5000); assert.equal(e.chave, 'Bearer chave-do-teste'); await recusa(() => M.envia('M-0001', { confirma: true }), 'não há o que enviar');
  assert.equal((await M.acompanha('M-0001')).status, 'FAZENDO A MALHA'); assert.equal((await M.acompanha('M-0001')).status, 'MALHA PRONTA'); await M.envia('M-0001', { confirma: true }); assert.deepEqual([pedidos.at(-1).c.mode, pedidos.at(-1).c.preview_task_id], ['refine', 't1']); await M.acompanha('M-0001'); const f = await M.acompanha('M-0001'); assert.equal(f.status, 'CONFERIDO'); assert.equal(f.conferencia.triangulos, 200);
  const g = M.integra('M-0001'); assert.equal(g.destino, 'assets/props/mochila_velha.glb'); assert.ok(P.existe(g.destino)); assert.match(P.le('build/LICENCAS.txt'), /mochila_velha\.glb[\s\S]*Meshy/); assert.equal(F.le(g.tarefa).agente, 'mundo'); await recusa(() => M.integra('M-0001'), 'só entra no jogo o que foi conferido');
});
test('modelo estragado não entra, e não troca arquivo que já existe', async () => {
  M.prepara({ pedido: 'x', descricao: 'Old lantern', nome: 'lampiao' }); const f = path.join(P.base, 'ruim.glb'); fs.writeFileSync(f, glb({ estraga: true })); assert.equal((await M.recebe('M-0002', f)).status, 'REPROVADO'); await recusa(() => M.integra('M-0002'), 'REPROVADO'); fs.writeFileSync(f, glb({ triangulos: 30 })); assert.equal((await M.recebe('M-0002', f)).status, 'CONFERIDO'); P.poe('assets/props/lampiao.glb', 'original'); await recusa(() => M.integra('M-0002'), 'já existe'); assert.equal(P.le('assets/props/lampiao.glb'), 'original');
});
test('sem acesso, diz que não tem acesso', async () => {
  for (const [r, texto] of [[[401, { message: 'Invalid API key' }], 'não aceitou a chave'], [[402, { message: 'x' }], 'créditos insuficientes'], [[429, { message: 'x' }], 'limite de pedidos'], [[500, { message: 'x' }], 'respondeu 500']]) { S.resposta = r; const e = await M.estado(); assert.equal(e.acesso, false); assert.equal(e.creditos, null); assert.ok(e.porque.includes(texto), e.porque); } S.resposta = null; const e = await M.estado(); assert.equal(e.acesso, true); assert.equal(e.creditos, 100);
  M.prepara({ pedido: 'x', descricao: 'Tin cup', nome: 'caneca' }); S.resposta = [500, { message: 'x' }]; const n = pedidos.length; await recusa(() => M.envia('M-0003', { confirma: true }), 'respondeu 500'); assert.equal(pedidos.length, n + 1, 'pedido que cobra não é repetido sozinho'); S.resposta = null; assert.equal(M.le('M-0003').status, 'PREPARADO'); assert.ok(!fs.readdirSync(pasta()).some((x) => fs.readFileSync(path.join(pasta(), x), 'utf8').includes('chave-do-teste')), 'a chave nunca é gravada');
});
test('a conexão do claude.ai só conta depois de confirmada, e fica só a data', async () => {
  assert.equal((await M.estado()).conexao, null); assert.match(await M.comando(['estado']), /claude\.ai: nunca confirmada[\s\S]*chave da API: 100 créditos/); assert.match(await M.comando(['confirmar']), /respondeu em 20\d\d-/); const c = JSON.parse(P.le('equipe/modelos/conexao.json')); assert.deepEqual(Object.keys(c), ['confirmada']); assert.equal((await M.estado()).conexao, c.confirmada); assert.match(await M.comando(['estado']), /claude\.ai: respondeu em/); assert.ok(M.pedidos().every((p) => /^M-\d+$/.test(p.id)), 'a anotação não é um pedido');
});
test('pedido mal escrito não sai', async () => { for (const [o, t] of [[{ pedido: 'x', descricao: 'y', nome: 'a', tipo: 'nave' }, 'tipo desconhecido'], [{ pedido: 'x', nome: 'a' }, 'falta --descricao'], [{ pedido: 'x', descricao: 'y' }, 'dê um --nome'], [{ pedido: 'x', descricao: 'y'.repeat(900), nome: 'a' }, 'o Meshy aceita 800'], [{ pedido: 'x', descricao: 'y', nome: 'a', triangulos: 9e5 }, 'aceita de 100'], [{ pedido: 'x', descricao: 'Tin cup', nome: 'caneca' }, 'já existe um pedido']]) await recusa(() => M.prepara(o), t); });
