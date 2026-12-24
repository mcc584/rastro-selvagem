import assert from 'node:assert/strict';
import path from 'node:path';
import { after, test } from 'node:test';
import { projeto } from './apoio.mjs';

const P = projeto(); after(P.limpa); const R = await import('../resultados.mjs'); const F = await import('../fila.mjs'); const arq = path.join(P.raiz, 'resumo.txt');
const RUIM = `PASSOU estilo (nenhum senão preso ao se errado)
PASSOU t1 serra (13 certos, 0 errados, 3.3 s, 4 s)
FALHOU t4 savana (97 certos, 2 errados, 21.0 s, 22 s): /tmp/x/t4_savana.txt
	FALHOU: acertou o bicho
PASSOU rede (3 jogadores, 45 s)
RECUSADO
`;

test('entende o resumo da bateria', () => {
  const t = R.interpreta(RUIM); assert.deepEqual(t.map((x) => [x.nome, x.mapa, x.ok]), [['estilo', '', true], ['t1', 'serra', true], ['t4', 'savana', false], ['rede', '', true]]); assert.deepEqual([t[1].certos, t[2].errados, t[1].segundos], [13, 2, 4]); assert.ok(t[2].detalhes.some((d) => d.includes('acertou o bicho'))); assert.deepEqual(R.interpreta(''), []);
});
test('portão recusado abre uma tarefa por teste, sem repetir, e não vale como aprovado', () => {
  P.poe('resumo.txt', RUIM); const a = R.registra(arq, 'tudo', { portao: 'mudança' }); assert.equal(a.aprovado, false); assert.deepEqual(a.tarefas, ['T-0001']); R.registra(arq, 'tudo', { portao: 'de novo' }); assert.equal(F.todas().length, 1); assert.equal(F.le('T-0001').vezes, 2); assert.equal(R.portaoValido().ok, false);
  P.poe('resumo.txt', ''); assert.equal(R.registra(arq, 'tudo', { portao: 'vazio' }).aprovado, false, 'bateria que não rodou nada não aprova');
});
test('aprovação vale só para os arquivos que foram testados', () => {
  P.poe('resumo.txt', 'PASSOU t1 serra (13 certos, 0 errados, 3.3 s, 4 s)\nPASSOU t4 savana (99 certos, 0 errados, 3.3 s, 4 s)\n'); assert.equal(R.registra(arq, 'rapido', { portao: 'rápido' }).aprovado, true); assert.equal(R.portaoValido().ok, false, 'bateria rápida não libera envio'); R.registra(arq, 'tudo', { portao: 'inteiro' }); assert.equal(R.portaoValido().ok, true);
  assert.equal(F.le('T-0001').status, 'PENDENTE', 'passar uma vez não fecha a tarefa'); assert.match(F.le('T-0001').historico.at(-1).oque, /passou no portão/); P.poe('equipe/diario.md', 'anotação'); assert.equal(R.portaoValido().ok, true, 'texto da equipe não invalida'); P.poe('scripts/hud.gd', 'extends Node\n#mudou\n'); assert.equal(R.portaoValido().ok, false);
});
