import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { after, test } from 'node:test';
import { projeto, roda } from './apoio.mjs';

const P = projeto({ comGit: true }); after(P.limpa); const V = await import('../versao.mjs'); const R = await import('../resultados.mjs'); const recusa = (f, ...t) => assert.throws(f, (e) => e instanceof V.Recusa && t.every((x) => e.message.includes(x)), `devia recusar com ${t}`);

test('ponto guarda tudo, inclusive arquivo novo, sem mexer no trabalho', () => {
  P.poe('scripts/hud.gd', 'extends Node\nvar a := 1\n'); P.poe('scripts/novo.gd', 'extends Node\n'); const antes = P.git('status', '--porcelain'); const p = V.ponto('antes de mexer'); assert.equal(p.n, '0001'); assert.equal(p.novo, true); assert.equal(P.git('status', '--porcelain'), antes, 'o estado do Git continua o mesmo');
  assert.equal(V.ponto('igual').novo, false, 'sem mudança, não cria outro'); assert.match(P.git('ls-tree', '-r', '--name-only', 'refs/pontos/0001'), /scripts\/novo\.gd/);
});
test('volta mostra antes, guarda o estado atual e não apaga nada', () => {
  P.poe('scripts/hud.gd', 'quebrado\n'); fs.rmSync(path.join(P.raiz, 'scripts/rede.gd')); P.poe('scripts/a mais.gd', 'sobra\n'); const s = V.volta('0001'); assert.equal(s.feito, false); assert.equal(P.le('scripts/hud.gd'), 'quebrado\n', 'sem --confirma, nada muda'); assert.equal(s.mudancas.length, 3);
  const r = V.volta('0001', { confirma: true }); assert.equal(r.feito, true); assert.equal(P.le('scripts/hud.gd'), 'extends Node\nvar a := 1\n'); assert.equal(P.le('scripts/rede.gd'), 'extends Node\n'); assert.equal(P.existe('scripts/a mais.gd'), false); assert.equal(P.le(`${r.sobras}/scripts/a mais.gd`), 'sobra\n', 'o que sobrou foi guardado');
  V.volta(r.guardado, { confirma: true }); assert.equal(P.le('scripts/hud.gd'), 'quebrado\n', 'dá para desfazer a volta'); assert.equal(P.le('scripts/a mais.gd'), 'sobra\n'); V.volta('0001', { confirma: true }); recusa(() => V.volta('0999'), 'não existe');
});
test('não publica sem portão, com mudança solta, com número trocado ou com dado de pessoa', () => {
  recusa(() => V.publica('1.2.0'), 'portão', 'fora do histórico'); P.git('add', '-A'); P.git('commit', '-qm', 'mudanças'); recusa(() => V.publica('1.3.0'), 'project.godot diz 1.2.0'); recusa(() => V.publica('1.2.0'), 'nenhum portão');
  P.poe('resumo.txt', 'PASSOU t1 serra (3 certos, 0 errados, 1.0 s, 2 s)\n'); R.registra(path.join(P.raiz, 'resumo.txt'), 'tudo', { portao: 'teste' }); fs.rmSync(path.join(P.raiz, 'resumo.txt')); P.git('add', '-A'); P.git('commit', '-qm', 'portão'); assert.deepEqual(V.impedimentos('1.2.0'), []);
  P.poe('notas.md', `escreva para ${'fulano'}@${'correio.com.br'}\n`); P.git('add', '-A'); P.git('commit', '-qm', 'com e-mail'); recusa(() => V.publica('1.2.0'), 'dados que não podem ser públicos', 'notas.md:1'); P.git('rm', '-q', 'notas.md'); P.git('commit', '-qm', 'tira');
});
test('publica marca a versão, avança o ramo estável e envia', () => {
  const s = V.publica('1.2.0', 'primeira'); assert.deepEqual(s.marcas, ['v1.2.0']); assert.equal(s.commitsDepoisDaEstavel, 0); const la = P.git('ls-remote', 'origin'); const h = P.git('rev-parse', 'HEAD'); for (const r of ['refs/heads/main', 'refs/heads/estavel']) assert.ok(la.includes(`${h}\t${r}`), r); assert.match(la, /refs\/tags\/v1\.2\.0/);
  recusa(() => V.publica('1.2.0'), 'já foi publicada'); P.poe('scripts/hud.gd', 'extends Node\nvar b := 2\n'); assert.match(V.impedimentos('1.2.0').join('\n'), /o jogo ou os testes mudaram depois do portão/);
});
test('acesso que não aceita marca: a versão e o ponto chegam do mesmo jeito', () => {
  const gancho = path.join(P.base, 'github.git/hooks/update'); fs.writeFileSync(gancho, '#!/bin/sh\ncase "$1" in refs/tags/*) echo "marca recusada" >&2; exit 1;; esac\n', { mode: 0o755 }); P.poe('project.godot', 'config/version="1.10.0"\n'); P.poe('export_presets.cfg', 'application/file_version="1.10.0.0"\napplication/product_version="1.10.0.0"\n'); P.poe('equipe/estado/r.txt', 'PASSOU t1 serra (3 certos, 0 errados, 1.0 s, 2 s)\n'); R.registra(path.join(P.raiz, 'equipe/estado/r.txt'), 'tudo', { portao: 'teste' }); P.git('add', '-A'); P.git('commit', '-qm', 'versão nova\n\nCo-Authored-By: Equipe <equipe@localhost>');
  const s = V.publica('1.10.0', 'segunda'); assert.match(s.aviso, /marca v1\.10\.0 ficou só nesta máquina/); assert.deepEqual(s.marcas, ['v1.10.0', 'v1.2.0'], '1.10 vem depois de 1.2'); const la = P.git('ls-remote', 'origin'); assert.ok(!la.includes('v1.10.0')); assert.ok(la.includes(`${P.git('rev-parse', 'HEAD')}\trefs/heads/estavel`)); assert.match(P.git('log', '-1', '--format=%B'), /Versão 1\.10\.0 publicada\n\nCo-Authored-By: Equipe/);
  P.git('tag', '-d', 'v1.10.0'); assert.deepEqual(V.numeros().marcas, ['v1.10.0', 'v1.2.0'], 'outra sessão sabe pelo arquivo'); recusa(() => V.publica('1.10.0'), 'já foi publicada'); assert.equal(V.volta('v1.10.0').feito, false); P.poe('scripts/hud.gd', 'extends Node\nvar c := 3\n'); const p = V.ponto('guardar fora sem marca', { envia: true }); assert.ok(P.git('ls-remote', '--heads', 'origin').includes(`refs/heads/pontos/${p.marca}`)); fs.rmSync(gancho); P.git('checkout', '-q', '--', 'scripts/hud.gd');
});
test('ponto enviado vira marca no repositório, mas chave de acesso não sai daqui', () => {
  const p = V.ponto('para guardar fora', { envia: true }); assert.match(p.marca, /^ponto-\d{8}-\d{4}$/); assert.ok(P.git('ls-remote', '--tags', 'origin').includes(p.marca)); P.poe('segredo.txt', `token = ${'ghp_'}${'a1B2'.repeat(9)}\n`); recusa(() => V.ponto('com chave', { envia: true }), 'não enviei', 'segredo.txt:1'); fs.rmSync(path.join(P.raiz, 'segredo.txt'));
});
test('o número de uma tarefa nova não repete o que outra sessão já enviou', async () => {
  const F = await import('../fila.mjs'); P.poe('equipe/tarefas/T-0007.json', '{}'); P.git('add', '-A'); P.git('commit', '-qm', 'tarefa de outra sessão'); P.git('push', '-q', 'origin', 'main'); fs.rmSync(path.join(P.raiz, 'equipe/tarefas/T-0007.json')); assert.equal(F.nova({ titulo: 'Depois da outra sessão' }).tarefa.id, 'T-0008');
});
test('pela linha de comando', () => { const r = roda('versao.mjs', ['lista']); assert.equal(r.status, 0); assert.match(r.stdout, /0001 .*antes de mexer/); assert.match(r.stdout, /v1\.2\.0/); assert.equal(roda('versao.mjs', ['publica', '1.2.0']).status, 1); });
