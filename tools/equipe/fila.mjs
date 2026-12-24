#!/usr/bin/env node
// Fila central da equipe: uma tarefa por arquivo em equipe/tarefas/. Vale como módulo e como comando.
import fs from 'node:fs';
import path from 'node:path';
import { RAIZ, EQUIPE, TAREFAS, agora, legivel, gravaJson, grava, leJson, comTrava, agentes, argumentos, lista as emLista, principal, git, temGit } from './base.mjs';

export const ESTADOS = ['PENDENTE', 'EM ANÁLISE', 'EM EXECUÇÃO', 'AGUARDANDO REVISÃO', 'EM TESTES', 'CONCLUÍDA', 'FALHOU'];
export const PRIORIDADES = ['CRÍTICA', 'ALTA', 'MÉDIA', 'BAIXA'];
export const ATIVOS = ['EM ANÁLISE', 'EM EXECUÇÃO', 'AGUARDANDO REVISÃO', 'EM TESTES'];
const PASSOS = {
  'PENDENTE': ['EM ANÁLISE', 'EM EXECUÇÃO', 'FALHOU'],
  'EM ANÁLISE': ['PENDENTE', 'EM EXECUÇÃO', 'FALHOU'],
  'EM EXECUÇÃO': ['AGUARDANDO REVISÃO', 'PENDENTE', 'FALHOU'],
  'AGUARDANDO REVISÃO': ['EM TESTES', 'EM EXECUÇÃO', 'PENDENTE', 'FALHOU'],
  'EM TESTES': ['CONCLUÍDA', 'EM EXECUÇÃO', 'PENDENTE', 'FALHOU'],
  'CONCLUÍDA': ['PENDENTE'],
  'FALHOU': ['PENDENTE'],
};
export class Recusa extends Error {}
const nega = (m) => { throw new Recusa(m); };

const semAcento = (s) => String(s).normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const igual = (l, s) => l.find((x) => semAcento(x).toLowerCase() === semAcento(s).toLowerCase().replace(/[-_]/g, ' '));
export const estadoDe = (s) => igual(ESTADOS, s) ?? nega(`estado desconhecido: ${s}. Existem: ${ESTADOS.join(', ')}`);
export const prioridadeDe = (s) => igual(PRIORIDADES, s) ?? nega(`prioridade desconhecida: ${s}. Existem: ${PRIORIDADES.join(', ')}`);
export const chaveDe = (s) => semAcento(s).toLowerCase().replace(/[^a-z0-9:]+/g, '-').replace(/^-|-$/g, '').slice(0, 90);
const palavras = (s) => new Set(semAcento(s).toLowerCase().split(/[^a-z0-9]+/).filter((p) => p.length > 2));
export function parecidas(a, b) {
  const x = palavras(a); const y = palavras(b); if (!x.size || !y.size) return 0;
  const c = [...x].filter((p) => y.has(p)).length; return c / (x.size + y.size - c);
}
/** Caminho dentro do projeto, com barra normal; pasta termina em "/". */
export function caminho(p) {
  const s = String(p).replace(/\\/g, '/'); const r = path.relative(RAIZ, path.resolve(RAIZ, s)).replace(/\\/g, '/');
  if (!r || r.startsWith('..')) nega(`fora do projeto: ${p}`);
  return s.endsWith('/') ? `${r}/` : r;
}
export const chocam = (a, b) => a === b || (a.endsWith('/') && b.startsWith(a)) || (b.endsWith('/') && a.startsWith(b));

const arquivo = (id) => path.join(TAREFAS, `${id}.json`);
export function todas() {
  if (!fs.existsSync(TAREFAS)) return [];
  return fs.readdirSync(TAREFAS).filter((f) => /^T-\d{4,}\.json$/.test(f)).sort().map((f) => leJson(path.join(TAREFAS, f))).filter(Boolean);
}
export const le = (id) => leJson(arquivo(id)) ?? nega(`não existe a tarefa ${id}`);
const salva = (t) => { t.atualizada = agora(); gravaJson(arquivo(t.id), t); return t; };
const conta = (t, por, oque) => t.historico.push({ quando: agora(), por: por || 'equipe', oque });
const usa = (faz) => comTrava('fila', () => { const r = faz(); grava(path.join(EQUIPE, 'fila.md'), emTexto(todas())); return r; });

/** Números que outra sessão já usou no repositório: evita duas tarefas diferentes com o mesmo número. */
const jaUsados = () => (temGit() ? [...git('ls-tree', '--name-only', 'origin/main', 'equipe/tarefas/').saida.matchAll(/T-(\d+)\.json/g)].map((m) => Number(m[1])) : []);
export function nova({ titulo, descricao = '', prioridade = 'MÉDIA', agente = '', depende = [], reserva = [], chave = '', origem = 'equipe', mesmoAssim = false }) {
  titulo = String(titulo ?? '').trim(); if (!titulo) nega('falta o título da tarefa');
  return usa(() => {
    const T = todas(); const k = chave ? chaveDe(chave) : chaveDe(titulo);
    const abertas = T.filter((t) => !['CONCLUÍDA', 'FALHOU'].includes(t.status));
    const mesma = abertas.find((t) => t.chave === k);
    if (mesma) { mesma.vezes = (mesma.vezes || 1) + 1; conta(mesma, origem, `apareceu de novo${descricao && descricao !== mesma.descricao ? `: ${descricao.slice(0, 300)}` : ''}`); salva(mesma); return { tarefa: mesma, repetida: true }; }
    const perto = !chave && !mesmoAssim && abertas.find((t) => parecidas(t.titulo, titulo) >= 0.7);
    if (perto) nega(`já existe uma parecida: ${perto.id} "${perto.titulo}" (${perto.status}). Se for outra coisa, repita com --mesmo-assim`);
    const dep = emLista(depende); for (const d of dep) if (!T.some((t) => t.id === d)) nega(`depende de ${d}, que não existe`);
    if (agente && !agentes().some((a) => a.nome === agente)) nega(`não existe o agente "${agente}"`);
    const n = Math.max(0, ...T.map((t) => Number(t.id.slice(2))), ...jaUsados()) + 1;
    const t = { id: `T-${String(n).padStart(4, '0')}`, titulo, descricao: String(descricao), prioridade: prioridadeDe(prioridade), agente, depende: dep, reserva: emLista(reserva).map(caminho), origem, chave: k, criada: agora(), atualizada: agora(), status: 'PENDENTE', pulso: null, agente_id: null, arquivos: [], resultado: '', testes: [], recusas: 0, vezes: 1, historico: [] };
    conta(t, origem, 'criada'); return { tarefa: salva(t), repetida: false };
  });
}

function passa(t, para, por, oque) {
  if (!PASSOS[t.status].includes(para)) nega(`${t.id} está ${t.status}: dali não vai para ${para}. Pode ir para: ${PASSOS[t.status].join(', ')}`);
  conta(t, por, `${t.status} → ${para}${oque ? `: ${oque}` : ''}`); t.status = para; t.pulso = ATIVOS.includes(para) ? agora() : null; return t;
}
const falta = (t, T) => t.depende.filter((d) => T.find((x) => x.id === d)?.status !== 'CONCLUÍDA');
/** Tarefas em andamento que reservaram algum arquivo que esta também quer. */
export const presas = (t, T) => T.filter((o) => o.id !== t.id && ATIVOS.includes(o.status) && o.status !== 'EM ANÁLISE' && [...o.reserva, ...o.arquivos].some((a) => t.reserva.some((b) => chocam(a, b))));

export const analisar = (id, por) => usa(() => salva(passa(le(id), 'EM ANÁLISE', por)));
export function comecar(id, por, reserva = []) {
  return usa(() => {
    const t = le(id); const T = todas(); const f = falta(t, T); if (f.length) nega(`${id} espera ${f.join(', ')} terminar`);
    if (reserva.length) t.reserva = [...new Set([...t.reserva, ...reserva.map(caminho)])];
    const c = presas(t, T); if (c.length) nega(`${id} mexe em arquivo que está com ${c.map((o) => `${o.id} (${o.agente || 'sem agente'}: ${o.reserva.join(', ')})`).join('; ')}`);
    if (por) t.agente = por; if (!t.agente) nega('diga quem faz: --por <agente>');
    return salva(passa(t, 'EM EXECUÇÃO', t.agente));
  });
}
/** Mais arquivos no meio do trabalho: só se estiverem livres. */
export const reservar = (id, arqs, por) => usa(() => {
  const t = le(id); if (!ATIVOS.includes(t.status)) nega(`${id} não está em andamento`); const novos = arqs.map(caminho);
  const c = presas({ ...t, reserva: novos }, todas()); if (c.length) nega(`${novos.join(', ')} está com ${c.map((o) => o.id).join(', ')}`);
  t.reserva = [...new Set([...t.reserva, ...novos])]; conta(t, por, `reservou ${novos.join(', ')}`); return salva(t);
});
const prova = (t, texto, ok) => { for (const x of emLista([].concat(texto ?? []).flat())) t.testes.push({ quando: agora(), oque: x, ok }); };
export const entregar = (id, { resultado, testes = [], arquivos = [], por }) => usa(() => {
  const t = le(id); if (!resultado) nega('diga o resultado: --resultado "o que mudou"');
  t.resultado = resultado; t.arquivos = [...new Set([...t.arquivos, ...arquivos.map(caminho)])]; prova(t, testes, true); return salva(passa(t, 'AGUARDANDO REVISÃO', por || t.agente, resultado.slice(0, 200)));
});
export const testar = (id, por) => usa(() => salva(passa(le(id), 'EM TESTES', por)));
export const aprovar = (id, { testes = [], por }) => usa(() => {
  const t = le(id); prova(t, testes, true);
  if (!t.testes.some((x) => x.ok)) nega(`${id} não tem nenhum teste aprovado registrado. Use --teste "comando: resultado"`);
  if (!t.resultado) nega(`${id} não tem resultado escrito`);
  return salva(passa(t, 'CONCLUÍDA', por));
});
export const recusar = (id, { motivo, testes = [], por }) => usa(() => {
  const t = le(id); if (!motivo) nega('diga por que recusou: --motivo'); prova(t, testes, false); t.recusas += 1; return salva(passa(t, 'EM EXECUÇÃO', por, `recusada (${t.recusas}ª vez): ${motivo}`));
});
export const falhou = (id, { motivo, por }) => usa(() => { if (!motivo) nega('diga por que falhou: --motivo'); const t = le(id); t.resultado = t.resultado || motivo; return salva(passa(t, 'FALHOU', por, motivo)); });
export const reabrir = (id, { motivo, por }) => usa(() => { if (!motivo) nega('diga por que reabrir: --motivo'); return salva(passa(le(id), 'PENDENTE', por, motivo)); });
export const anotar = (id, texto, por) => usa(() => { const t = le(id); conta(t, por, texto); return salva(t); });

/** Chamado pelos ganchos a cada arquivo mexido: marca o arquivo e mostra que a tarefa está viva. Não regrava a lista em texto. */
export const pulso = (id, arqs = [], agenteId = null) => comTrava('fila', () => {
  const t = leJson(arquivo(id)); if (!t || !ATIVOS.includes(t.status)) return null;
  const novos = arqs.filter((a) => !t.arquivos.includes(a)); t.arquivos.push(...novos); t.pulso = agora(); if (agenteId) t.agente_id = agenteId; gravaJson(arquivo(id), t); return t;
});

/** O que pode começar agora: dependências prontas, arquivos livres, uma tarefa por agente e sem briga entre as próprias escolhidas. */
export function proximas(max = 2, T = todas()) {
  const rodando = T.filter((t) => ATIVOS.includes(t.status)); const escolhidas = []; const esperando = [];
  const ordem = T.filter((t) => t.status === 'PENDENTE').sort((a, b) => PRIORIDADES.indexOf(a.prioridade) - PRIORIDADES.indexOf(b.prioridade) || a.id.localeCompare(b.id));
  for (const t of ordem) {
    const f = falta(t, T); const c = presas(t, T); const e = escolhidas.find((o) => o.reserva.some((a) => t.reserva.some((b) => chocam(a, b)))); const mesmo = t.agente && [...rodando, ...escolhidas].find((o) => o.agente === t.agente);
    if (f.length) esperando.push({ t, porque: `espera ${f.join(', ')}` });
    else if (c.length) esperando.push({ t, porque: `arquivo com ${c.map((o) => o.id).join(', ')}` });
    else if (e) esperando.push({ t, porque: `mexe no mesmo arquivo que ${e.id}` });
    else if (mesmo) esperando.push({ t, porque: `espera ${mesmo.id}, do mesmo agente` });
    else if (rodando.length + escolhidas.length >= max) esperando.push({ t, porque: `rodam ${max} por vez; antes ${rodando.length + escolhidas.length > 1 ? 'vêm' : 'vem'} ${[...rodando, ...escolhidas].map((o) => o.id).join(' e ')}` });
    else escolhidas.push(t);
  }
  return { escolhidas, esperando, rodando };
}

/** Tarefa sem sinal de vida volta para a fila, com tudo o que já tinha sido feito anotado. */
export const recuperar = (minutos = 45, por = 'equipe') => usa(() => todas().filter((t) => ATIVOS.includes(t.status) && Date.now() - Date.parse(t.pulso ?? t.atualizada) > minutos * 60000).map((t) => {
  const de = t.status; t.agente_id = null; return salva(passa(t, 'PENDENTE', por, `interrompida; estava ${de} e sem sinal desde ${legivel(t.pulso ?? t.atualizada)}${t.arquivos.length ? `. Já mexeu em ${t.arquivos.join(', ')}` : ''}`));
}));

export function conferir(T = todas()) {
  const e = []; const ids = new Set(T.map((t) => t.id)); const nomes = new Set([...agentes().map((a) => a.nome), 'principal']);      // principal é a conversa que conduz, quando ela mesma faz a tarefa
  for (const t of T) {
    if (!ESTADOS.includes(t.status)) e.push(`${t.id}: estado inválido ${t.status}`);
    if (!PRIORIDADES.includes(t.prioridade)) e.push(`${t.id}: prioridade inválida ${t.prioridade}`);
    for (const d of t.depende) if (!ids.has(d)) e.push(`${t.id}: depende de ${d}, que não existe`);
    if (t.agente && !nomes.has(t.agente) && !['CONCLUÍDA', 'FALHOU'].includes(t.status)) e.push(`${t.id}: agente "${t.agente}" não existe`);
    if (t.status === 'CONCLUÍDA' && !t.testes.some((x) => x.ok)) e.push(`${t.id}: concluída sem teste`);
    const visto = new Set(); const volta = (x) => { if (visto.has(x)) return x === t.id; visto.add(x); return (T.find((o) => o.id === x)?.depende ?? []).some((d) => d === t.id || volta(d)); };
    if (t.depende.some(volta)) e.push(`${t.id}: dependência em círculo`);
  }
  const abertas = T.filter((t) => !['CONCLUÍDA', 'FALHOU'].includes(t.status)); const k = new Map();
  for (const t of abertas) { if (k.has(t.chave)) e.push(`${t.id}: repetida de ${k.get(t.chave)}`); k.set(t.chave, t.id); }
  for (const a of abertas) for (const b of abertas) if (a.id < b.id && [a, b].every((t) => ATIVOS.includes(t.status) && t.status !== 'EM ANÁLISE') && a.reserva.some((x) => b.reserva.some((y) => chocam(x, y)))) e.push(`${a.id} e ${b.id}: em andamento no mesmo arquivo`);
  return e;
}

export function emTexto(T) {
  const l = (t) => `- **${t.id}** ${t.titulo} (${t.prioridade.toLowerCase()}${t.agente ? `, \`${t.agente}\`` : ''}${t.depende.length ? `, depois de ${t.depende.join(', ')}` : ''})${t.vezes > 1 ? `, apareceu ${t.vezes} vezes` : ''}`;
  const s = ['# Fila da equipe', '', 'Gerada por `node tools/equipe/fila.mjs`; não edite aqui. Cada tarefa inteira está em `equipe/tarefas/`. O passo a passo da rodada está em `.claude/skills/rodada/SKILL.md`.', ''];
  for (const e of ['EM EXECUÇÃO', 'EM TESTES', 'AGUARDANDO REVISÃO', 'EM ANÁLISE', 'PENDENTE', 'FALHOU']) {
    const g = T.filter((t) => t.status === e).sort((a, b) => PRIORIDADES.indexOf(a.prioridade) - PRIORIDADES.indexOf(b.prioridade) || a.id.localeCompare(b.id)); if (g.length) s.push(`## ${e}`, ...g.map(l), '');
  }
  const c = T.filter((t) => t.status === 'CONCLUÍDA').sort((a, b) => b.atualizada.localeCompare(a.atualizada));
  s.push(`## CONCLUÍDA (${c.length})`, ...(c.length ? c.slice(0, 15).map((t) => `${l(t)}: ${t.resultado.split('\n')[0].slice(0, 220)}`) : ['(nenhuma ainda)']), ''); return s.join('\n');
}
export function ficha(t) {
  return [`${t.id}  ${t.titulo}`, `estado: ${t.status}   prioridade: ${t.prioridade}   agente: ${t.agente || 'a definir'}   criada: ${legivel(t.criada)} por ${t.origem}`,
    t.descricao && `descrição: ${t.descricao}`, t.depende.length && `depende de: ${t.depende.join(', ')}`, t.reserva.length && `arquivos reservados: ${t.reserva.join(', ')}`, t.arquivos.length && `arquivos modificados: ${t.arquivos.join(', ')}`,
    t.resultado && `resultado: ${t.resultado}`, t.testes.length && `testes:\n${t.testes.map((x) => `  ${x.ok ? 'passou' : 'falhou'}  ${x.oque}`).join('\n')}`, t.recusas && `recusada ${t.recusas} vez(es)`,
    `histórico:\n${t.historico.slice(-12).map((h) => `  ${legivel(h.quando)}  ${h.por}: ${h.oque}`).join('\n')}`].filter(Boolean).join('\n');
}

const AJUDA = `Fila central da equipe
  nova "título" [--descricao "..."] [--prioridade crítica|alta|média|baixa] [--agente nome] [--depende T-0001,T-0002] [--reserva scripts/rede.gd,shaders/] [--chave texto] [--origem dono]
  lista [--estado pendente] [--agente nome] [--json]      ver T-0001 [--json]      proximas [--max 2]
  analisar T-0001      comecar T-0001 --por agente [--reserva arquivos]      reservar T-0001 arquivos
  entregar T-0001 --resultado "..." --teste "comando: resultado" [--arquivos a,b]
  testar T-0001      aprovar T-0001 --teste "comando: resultado"      recusar T-0001 --motivo "..."
  falhou T-0001 --motivo "..."      reabrir T-0001 --motivo "..."      anotar T-0001 "texto"
  recuperar [--minutos 45]      conferir`;

export function comando(v) {
  const o = argumentos(v); const [c, id, ...resto] = o._; const por = o.por === true ? '' : o.por; const diz = (t) => `${t.id} ${t.status}: ${t.titulo}`; const provas = o.teste && o.teste !== true ? [o.teste] : [];
  switch (c) {
    case 'nova': { const r = nova({ titulo: [id, ...resto].join(' '), descricao: o.descricao === true ? '' : o.descricao, prioridade: o.prioridade, agente: o.agente, depende: o.depende, reserva: o.reserva, chave: o.chave, origem: o.origem, mesmoAssim: Boolean(o['mesmo-assim']) }); return o.json ? JSON.stringify(r.tarefa) : `${r.repetida ? 'já existia, anotei que apareceu de novo: ' : ''}${diz(r.tarefa)}`; }
    case 'lista': { const e = o.estado && estadoDe(o.estado); const T = todas().filter((t) => (!e || t.status === e) && (!o.agente || t.agente === o.agente)); return o.json ? JSON.stringify(T) : T.map((t) => `${t.id}  ${t.status.padEnd(18)} ${t.prioridade.padEnd(8)} ${(t.agente || '-').padEnd(15)} ${t.titulo}`).join('\n') || 'nenhuma tarefa'; }
    case 'ver': return o.json ? JSON.stringify(le(id)) : ficha(le(id));
    case 'proximas': { const p = proximas(Number(o.max) || 2); return [`em andamento: ${p.rodando.length ? p.rodando.map((t) => `${t.id} (${t.agente}, ${t.status})`).join(', ') : 'nenhuma'}`, 'podem começar agora, juntas:', ...(p.escolhidas.length ? p.escolhidas.map((t) => `  ${t.id}  ${t.prioridade}  ${t.agente || 'sem agente'}  ${t.titulo}`) : ['  nenhuma']), ...(p.esperando.length ? ['esperando:', ...p.esperando.map((x) => `  ${x.t.id}  ${x.porque}  ${x.t.titulo}`)] : [])].join('\n'); }
    case 'analisar': return diz(analisar(id, por));
    case 'comecar': return diz(comecar(id, por, emLista(o.reserva)));
    case 'reservar': return diz(reservar(id, resto.flatMap(emLista), por));
    case 'entregar': return diz(entregar(id, { resultado: o.resultado === true ? '' : o.resultado, testes: provas, arquivos: emLista(o.arquivos), por }));
    case 'testar': return diz(testar(id, por));
    case 'aprovar': return diz(aprovar(id, { testes: provas, por }));
    case 'recusar': return diz(recusar(id, { motivo: o.motivo === true ? '' : o.motivo, testes: provas, por }));
    case 'falhou': return diz(falhou(id, { motivo: o.motivo === true ? '' : o.motivo, por }));
    case 'reabrir': return diz(reabrir(id, { motivo: o.motivo === true ? '' : o.motivo, por }));
    case 'anotar': return diz(anotar(id, resto.join(' '), por));
    case 'recuperar': { const r = recuperar(o.minutos === undefined ? 45 : Number(o.minutos), por); return r.length ? r.map(diz).join('\n') : 'nenhuma tarefa interrompida'; }
    case 'conferir': { const e = conferir(); if (e.length) nega(e.join('\n')); return `${todas().length} tarefas, nenhum problema`; }
    default: return AJUDA;
  }
}
if (principal(import.meta.url)) {
  try { console.log(comando(process.argv.slice(2))); } catch (e) { console.error(e instanceof Recusa ? `recusado: ${e.message}` : e.stack); process.exit(e instanceof Recusa ? 1 : 2); }
}
