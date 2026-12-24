import assert from 'node:assert/strict';
import fs from 'node:fs';
import http from 'node:http';
import { createRequire } from 'node:module';
import path from 'node:path';
import { after, before, test } from 'node:test';
import { projeto } from './apoio.mjs';

const P = projeto({ comGit: true }); let srv; let porta; let F; let E; let N; let navegador = null; let semNavegador = '';
before(async () => {
  F = await import('../fila.mjs'); const R = await import('../resultados.mjs'); E = await import('../estado.mjs'); N = await import('../painel.mjs');
  const a = F.nova({ titulo: 'Tarefa <img src=x onerror=alert(1)> com sinal', agente: 'rede', prioridade: 'alta', reserva: ['scripts/rede.gd'] }).tarefa; F.comecar(a.id, 'rede'); F.nova({ titulo: 'Esperando a vez', agente: 'mundo' }); const c = F.nova({ titulo: 'Já terminada', agente: 'testes' }).tarefa; F.comecar(c.id, 'testes'); F.entregar(c.id, { resultado: 'feito', testes: ['t1: 13 certas'] }); F.testar(c.id); F.aprovar(c.id, {});
  P.poe('equipe/estado/r.txt', 'PASSOU t1 serra (13 certos, 0 errados, 3.3 s, 4 s)\nPASSOU rede serra (3 jogadores, 45 s)\nFALHOU t4 savana (97 certos, 2 errados, 21.0 s, 22 s): x\n'); R.registra(path.join(P.raiz, 'equipe/estado/r.txt'), 'tudo', { portao: 'mudança de teste' });
  for (let i = 0; i < 5; i++) for (const m of ['serra', 'pantanal']) fs.mkdirSync(path.join(P.raiz, 'equipe/relatorios'), { recursive: true }) || fs.appendFileSync(E.DESEMPENHO, `${JSON.stringify({ quando: `2026-12-2${i}T10:00:00Z`, mapa: m, quadro_ms: 2 + i / 10, abrir_s: 1.5, memoria_mb: 1200 + i, nucleos: 4 })}\n`);
  P.poe('equipe/arquitetura.json', JSON.stringify({ nota: 'n', camadas: [{ nome: 'Sistemas', blocos: [{ nome: 'Rede do jogo', agentes: ['rede'], arquivos: ['scripts/rede.gd'], testes: ['rede', 't4', 'windows'] }, { nome: 'Sombras', agentes: ['mundo'], arquivos: [], testes: [] }] }] }));
  srv = N.servidor(); await new Promise((r) => srv.listen(0, '127.0.0.1', r)); porta = srv.address().port;
  try { const { chromium } = createRequire(import.meta.url)('playwright'); navegador = await chromium.launch(); } catch (e) { semNavegador = `navegador não disponível nesta máquina: ${e.message.split('\n')[0]}`; }
});
after(async () => { await navegador?.close(); srv.close(); srv.closeAllConnections?.(); P.limpa(); });
const pede = (caminho, op = {}) => new Promise((r, x) => { const q = http.request({ host: '127.0.0.1', port: porta, path: caminho, method: op.metodo ?? 'GET', headers: { host: op.host ?? `127.0.0.1:${porta}` } }, (s) => { let c = ''; s.on('data', (d) => { c += d; }); s.on('end', () => r({ cod: s.statusCode, h: s.headers, c })); }); q.on('error', x); q.end(); });

test('os números vêm dos arquivos da equipe', async () => {
  const r = await pede('/api/estado'); assert.equal(r.cod, 200); const d = JSON.parse(r.c); assert.deepEqual([d.totais.agentes, d.totais.executando, d.totais.disponiveis, d.totais.concluidas, d.testes.aprovados, d.testes.reprovados], [11, 1, 10, 1, 2, 1]); assert.equal(d.totais.pendentes, 2, 'a que esperava e a que o teste reprovado abriu'); assert.equal(d.totais.erros, 1);
  const [b, s] = d.arquitetura.camadas[0].blocos; assert.deepEqual(b.testes.map((t) => [t.nome, t.ok]), [['rede', true], ['t4', false], ['windows', null]]); assert.deepEqual(b.tarefas, ['T-0001']); assert.deepEqual(s.testes, []);
});
test('só atende esta máquina, só lê, e não entrega arquivo de fora', async () => {
  assert.equal((await pede('/', { host: 'site-de-fora.com' })).cod, 403); assert.equal((await pede('/api/estado', { metodo: 'POST' })).cod, 405); for (const c of ['/../../etc/passwd', '/relatorio/../../project.godot', '/relatorio/%2e%2e%2fx.md', '/nada']) assert.equal((await pede(c)).cod, 404, c); assert.match((await pede('/')).h['content-security-policy'], /default-src 'none'/);
});
for (const [nome, largura, tema] of [['computador', 1280, 'light'], ['celular', 390, 'dark']]) test(`no navegador, tela de ${nome}`, async (t) => {
  if (!navegador) return t.skip(semNavegador); const pg = await navegador.newPage({ viewport: { width: largura, height: 900 }, colorScheme: tema }); const erros = []; pg.on('console', (m) => { if (m.type() === 'error') erros.push(m.text()); }); pg.on('pageerror', (e) => erros.push(e.message)); pg.on('dialog', (d) => { erros.push('abriu janela'); d.dismiss(); });
  await pg.goto(`http://127.0.0.1:${porta}/`); await pg.waitForFunction(() => document.querySelectorAll('.numero').length === 9); const n = Object.fromEntries(await pg.$$eval('.numero', (l) => l.map((e) => [e.querySelector('span').textContent, e.querySelector('b').textContent]))); const d = E.coleta();
  assert.deepEqual(n, { Agentes: String(d.totais.agentes), 'Trabalhando agora': String(d.totais.executando), 'Disponíveis': String(d.totais.disponiveis), 'Tarefas pendentes': String(d.totais.pendentes), 'Em andamento': String(d.totais.andamento), 'Tarefas concluídas': String(d.totais.concluidas), 'Erros em aberto': String(d.totais.erros), 'Testes aprovados': '2', 'Testes reprovados': '1' });
  assert.ok((await pg.textContent('#tarefas')).includes('Tarefa <img src=x onerror=alert(1)> com sinal'), 'texto de tarefa nunca vira página'); await pg.click('#filtros button:has-text("Concluídas")'); assert.match(await pg.textContent('#tarefas'), /T-0003[\s\S]*Já terminada/); assert.equal(await pg.locator('#desempenho svg').count(), 2); assert.match(await pg.textContent('#desempenho'), /Costa da Savana\s*Ainda não medido/);
  await pg.click('#medidas button:has-text("Memória")'); await pg.locator('#desempenho svg').first().hover({ position: { x: 60, y: 40 } }); assert.match(await pg.textContent('#desempenho .carta:first-child .dica'), /MB/); assert.match(await pg.textContent('#arquitetura'), /rede passou[\s\S]*t4 falhou[\s\S]*windows não medido[\s\S]*conferido por foto/);
  assert.ok(await pg.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'a página não passa da largura da tela'); assert.deepEqual(erros, []); await pg.close();
});
test('o retrato funciona sozinho, sem servidor', async (t) => {
  const f = path.join(P.base, 'retrato.html'); fs.writeFileSync(f, N.retrato()); assert.ok(!/<img src=x/.test(fs.readFileSync(f, 'utf8'))); if (!navegador) return t.skip(semNavegador); const pg = await navegador.newPage(); const erros = []; pg.on('pageerror', (e) => erros.push(e.message)); await pg.goto(`file://${f}`); await pg.waitForSelector('.numero'); assert.match(await pg.textContent('#quando'), /Retrato de/); assert.equal(await pg.isVisible('#aviso'), false); assert.deepEqual(erros, []); await pg.close();
});
