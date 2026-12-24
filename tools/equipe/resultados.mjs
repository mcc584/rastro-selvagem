#!/usr/bin/env node
// Lê o resumo de uma bateria (linhas PASSOU e FALHOU), guarda no histórico e abre tarefa para o que falhou.
// Uso: resultados.mjs registra <resumo.txt> <nivel> [--portao "o que mudou"] [--sem-tarefa]      resultados.mjs mostra [quantos]
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { RAIZ, ESTADO, PORTOES, agora, legivel, acrescenta, leLinhas, gravaJson, leJson, git, temGit, argumentos, principal } from './base.mjs';
import { nova, todas, anotar } from './fila.mjs';

export const SOLTOS = path.join(ESTADO, 'testes.jsonl');      // testes avulsos ficam só nesta máquina
export const APROVADO = path.join(ESTADO, 'portao.json');
const chave = (t) => `teste:${t.nome}${t.mapa ? `:${t.mapa}` : ''}`;
export const DO_JOGO = ['project.godot', 'export_presets.cfg', 'scenes', 'scripts', 'shaders', 'assets', 'tools/testes'];

/** Impressão digital do jogo: muda se qualquer arquivo dele mudar. Nome, tamanho e, nos textos, o conteúdo. */
export function digital(raiz = RAIZ) {
  const h = crypto.createHash('sha256');
  const anda = (rel) => {
    const p = path.join(raiz, rel); if (!fs.existsSync(p)) return; const s = fs.statSync(p);
    if (s.isDirectory()) { for (const f of fs.readdirSync(p).sort()) if (!f.startsWith('.') && f !== '__pycache__') anda(`${rel}/${f}`); return; }
    if (/\.(novo|tmp|uid)$/.test(rel)) return;
    h.update(`${rel}\0${s.size}\0`); if (/\.(gd|gdshader|gdshaderinc|tscn|tres|cfg|godot|json|sh|py)$/.test(rel)) h.update(fs.readFileSync(p));
  };
  DO_JOGO.forEach(anda); return h.digest('hex').slice(0, 24);
}

export function interpreta(texto) {
  const testes = []; let atual = null;
  for (const l of texto.split(/\r?\n/)) {
    const m = l.match(/^(PASSOU|FALHOU) (\S+)(?: (serra|pantanal|savana))?(?=[ :]|$)(.*)$/);
    if (!m) { if (atual && !atual.ok && /FALHOU|SCRIPT ERROR|preso|:\d+/.test(l)) atual.detalhes.push(l.trim().slice(0, 300)); continue; }
    if (atual && !atual.ok && m[1] === 'FALHOU' && m[2] === ':') continue;
    const r = m[4]; const n = (re) => { const x = r.match(re); return x ? Number(x[1]) : null; };
    atual = { nome: m[2].replace(/:$/, ''), mapa: m[3] ?? '', ok: m[1] === 'PASSOU', certos: n(/(\d+) certos/), errados: n(/(\d+) errados/), segundos: n(/, (\d+) s\)/), detalhes: [] };
    if (!atual.ok) atual.detalhes.push(l.trim().slice(0, 300)); testes.push(atual);
  }
  return testes;
}

export function registra(arq, nivel, { portao = '', semTarefa = false } = {}) {
  const testes = interpreta(fs.readFileSync(arq, 'utf8')); const ruins = testes.filter((t) => !t.ok);
  const l = { quando: agora(), nivel, passou: testes.length - ruins.length, falhou: ruins.length, conferencias: testes.reduce((s, t) => s + (t.certos ?? 0), 0), nomes: [...new Set(testes.map((t) => t.nome))], commit: temGit() ? git('rev-parse', '--short', 'HEAD').saida : '', falhas: ruins.map((t) => ({ teste: t.nome, mapa: t.mapa, detalhes: t.detalhes.slice(0, 4) })) };
  const tarefas = [];
  if (portao) {
    l.portao = portao; l.aprovado = testes.length > 0 && !ruins.length; acrescenta(PORTOES, l);
    if (l.aprovado && nivel === 'tudo') gravaJson(APROVADO, { quando: l.quando, digital: digital(), passou: l.passou, oque: portao });
  } else acrescenta(SOLTOS, l);
  if (portao && !semTarefa) for (const t of ruins) {
    const r = nova({ titulo: `Teste ${t.nome}${t.mapa ? ` no mapa ${t.mapa}` : ''} falhou`, chave: chave(t), prioridade: 'ALTA', agente: 'bugs', origem: 'portão', descricao: `Repetir: tools/testes/rodar.sh ${t.nome}\n${t.detalhes.join('\n')}` }); tarefas.push(`${r.tarefa.id}${r.repetida ? ' (já existia)' : ''}`);
  }
  // teste que voltou a passar não fecha a tarefa sozinho: pode ser falha por sorteio
  if (portao) for (const t of testes.filter((x) => x.ok)) { const a = todas().find((x) => x.chave === chave(t) && x.status === 'PENDENTE'); if (a) anotar(a.id, `passou no portão de ${legivel(l.quando)}; confirmar se foi conserto ou sorteio`, 'portão'); }
  return { ...l, tarefas };
}
export const historico = () => [...leLinhas(PORTOES), ...leLinhas(SOLTOS)].sort((a, b) => a.quando.localeCompare(b.quando));
/** O último resultado de um teste, esteja ele em um portão ou em uma rodada avulsa. Nulo se nunca rodou nesta máquina nem em um portão. */
export function ultimoDe(nome, H = historico()) { const l = H.filter((h) => h.nomes?.includes(nome)).at(-1); return l ? { ok: !l.falhas.some((f) => f.teste === nome), quando: l.quando } : null; }
/** O portão aprovado ainda vale para os arquivos que estão aqui agora? */
export function portaoValido() { const p = leJson(APROVADO); if (!p) return { ok: false, porque: 'nenhum portão "tudo" aprovado nesta máquina' }; return p.digital === digital() ? { ok: true, ...p } : { ok: false, porque: `o jogo ou os testes mudaram depois do portão aprovado em ${legivel(p.quando)}` }; }

if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2)); const [c, a, b] = o._;
  if (c === 'registra') {
    const r = registra(a, b || 'avulso', { portao: o.portao === true ? 'sem descrição' : o.portao, semTarefa: Boolean(o['sem-tarefa']) });
    console.log(`registrado: ${r.passou} passaram, ${r.falhou} falharam${r.tarefas.length ? `; tarefas ${r.tarefas.join(', ')}` : ''}`);
  } else if (c === 'valido') { const v = portaoValido(); console.log(v.ok ? `aprovado em ${legivel(v.quando)}, ${v.passou} testes, e nada mudou desde então` : v.porque); process.exit(v.ok ? 0 : 1); } else for (const l of historico().slice(-(Number(a) || 10))) console.log(`${legivel(l.quando)}  ${l.nivel.padEnd(8)} ${l.passou} passaram, ${l.falhou} falharam${l.portao ? `  ${l.aprovado ? 'APROVADO' : 'RECUSADO'}: ${l.portao}` : ''}`);
}
