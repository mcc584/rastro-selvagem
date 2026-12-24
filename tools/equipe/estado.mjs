#!/usr/bin/env node
// Junta o estado real da equipe a partir dos arquivos. O painel, o /status, o /equipe e o /relatorio leem daqui; o que não foi medido aparece como não medido.
// Uso: estado.mjs equipe | status | relatorio [--dias 7] [--grava] | arquitetura [--grava] | json
import fs from 'node:fs';
import path from 'node:path';
import { RAIZ, ESTADO, RELATORIOS, agora, carimbo, legivel, leJson, leLinhas, grava, git, temGit, agentes, skills, areas, argumentos, principal } from './base.mjs';
import { todas, proximas, chocam, ATIVOS, PRIORIDADES } from './fila.mjs';
import { historico, portaoValido, ultimoDe } from './resultados.mjs';
import { situacao, pontos } from './versao.mjs';

export const DESEMPENHO = path.join(RELATORIOS, 'desempenho.jsonl');
export const ULTIMO = path.join(ESTADO, 'ultima_passada.json');      // é desta máquina: não vai para o repositório
const aberta = (t) => !['CONCLUÍDA', 'FALHOU'].includes(t.status);
/** O desenho do jogo em camadas, com o que existe de verdade em cada bloco: quem cuida, último resultado dos testes e tarefas abertas nos arquivos dele. */
function arquitetura(T, H) {
  const a = leJson(path.join(RAIZ, 'equipe', 'arquitetura.json')); if (!a) return null; const ab = T.filter(aberta);
  return { nota: a.nota ?? '', camadas: a.camadas.map((c) => ({ nome: c.nome, blocos: c.blocos.map((b) => ({ nome: b.nome, agentes: b.agentes, arquivos: b.arquivos, testes: b.testes.map((t) => ({ nome: t, ...(ultimoDe(t, H) ?? { ok: null, quando: null }) })), tarefas: ab.filter((t) => [...t.reserva, ...t.arquivos].some((x) => b.arquivos.some((y) => chocam(x, y)))).map((t) => t.id) })) })) };
}

/** O mesmo desenho em texto, para agente e gente lerem: equipe/arquitetura.md sai daqui e não se edita. */
export const ARQUITETURA_MD = path.join(RAIZ, 'equipe', 'arquitetura.md');
export function textoArquitetura() {
  const a = leJson(path.join(RAIZ, 'equipe', 'arquitetura.json')); if (!a?.camadas) return ''; const c = (l) => l.map((x) => `\`${x}\``).join(', '); const nos = new Set(a.camadas.flatMap((x) => x.blocos.flatMap((b) => b.agentes)));
  const s = ['# Arquitetura do jogo e quem cuida de cada parte', '', 'Gerado de `equipe/arquitetura.json` por `node tools/equipe/estado.mjs arquitetura --grava`. Não edite aqui.', '', a.origem, '']; a.camadas.forEach((x, i) => s.push(`## ${i + 1}. ${x.nome}`, '| Bloco | Quem cuida | Arquivos | Testes |', '|---|---|---|---|', ...x.blocos.map((b) => `| ${b.nome} | ${c(b.agentes)} | ${c(b.arquivos)} | ${b.testes.length ? c(b.testes) : 'foto do jogo rodando'} |`), ''));
  const fora = Object.keys(areas()).filter((n) => !nos.has(n)); if (fora.length) s.push('## Em todas as camadas', ...fora.map((n) => `- \`${n}\`: ${areas()[n].area}.`), ''); if (a.regras?.length) s.push('## Regras', ...a.regras.map((r) => `- ${r}`), ''); return s.join('\n');
}

export function coleta() {
  const T = todas(); const A = areas(); const H = historico(); const portoes = H.filter((x) => x.portao); const V = portaoValido(); const monitor = leJson(ULTIMO); const conf = leJson(path.join(RAIZ, '.claude', 'settings.json'), {}); const mcp = leJson(path.join(RAIZ, '.mcp.json'), {});
  const ag = agentes().map((a) => {
    const m = T.filter((t) => t.agente === a.nome); const agoraT = m.find((t) => ATIVOS.includes(t.status));
    return { nome: a.nome, grupo: A[a.nome]?.grupo ?? 'sem grupo', area: A[a.nome]?.area ?? a.descricao, cor: a.dados?.color ?? '', ferramentas: a.ferramentas.length, agora: agoraT ? { id: agoraT.id, titulo: agoraT.titulo, status: agoraT.status, sinal: agoraT.pulso } : null, pendentes: m.filter((t) => t.status === 'PENDENTE').length, concluidas: m.filter((t) => t.status === 'CONCLUÍDA').length, recusas: m.reduce((s, t) => s + (t.recusas || 0), 0), falhas: m.filter((t) => t.status === 'FALHOU').length };
  });
  const p = proximas(2, T); const erros = T.filter((t) => aberta(t) && ['monitor', 'portão', 'auditoria', 'bugs', 'testes'].includes(t.origem)); const u = portoes.at(-1) ?? null; const D = leLinhas(DESEMPENHO);
  const log = temGit() ? git('log', '-25', '--format=%h%x09%cI%x09%s').saida.split('\n').filter(Boolean).map((l) => { const [hash, quando, oque] = l.split('\t'); return { hash, quando: new Date(quando).toISOString().replace(/\.\d+Z/, 'Z'), oque }; }) : [];
  return {
    quando: agora(), versao: temGit() ? situacao() : { versao: '', portao: V.ok ? 'aprovado' : V.porque },
    totais: { agentes: ag.length, executando: ag.filter((a) => a.agora).length, disponiveis: ag.filter((a) => !a.agora).length, pendentes: T.filter((t) => t.status === 'PENDENTE').length, andamento: T.filter((t) => ATIVOS.includes(t.status)).length, concluidas: T.filter((t) => t.status === 'CONCLUÍDA').length, falharam: T.filter((t) => t.status === 'FALHOU').length, erros: erros.length, problemasMonitor: monitor ? monitor.problemas.length : null },
    agentes: ag, tarefas: T.map((t) => ({ id: t.id, titulo: t.titulo, status: t.status, prioridade: t.prioridade, agente: t.agente, depende: t.depende, criada: t.criada, atualizada: t.atualizada, resultado: t.resultado, arquivos: t.arquivos, testes: t.testes.length, recusas: t.recusas, origem: t.origem })), proximas: p.escolhidas.map((t) => t.id), esperando: p.esperando.map((x) => ({ id: x.t.id, porque: x.porque })), erros: erros.map((t) => t.id),
    testes: { valido: V.ok, porque: V.ok ? '' : V.porque, ultimo: u, portoes: portoes.slice(-30), aprovados: u?.passou ?? null, reprovados: u?.falhou ?? null }, monitor, desempenho: D.slice(-90), historico: log, pontos: pontos().slice(-10),
    skills: skills().filter((s) => s.dados?.['user-invocable'] !== 'false').map((s) => s.nome), ganchos: Object.keys(conf.hooks ?? {}), mcp: Object.keys(mcp.mcpServers ?? {}), arquitetura: arquitetura(T, H),
  };
}

export function textoEquipe(e = coleta()) {
  const g = new Map(); for (const a of e.agentes) g.set(a.grupo, [...(g.get(a.grupo) ?? []), a]);
  const s = [`${e.totais.agentes} agentes: ${e.totais.executando} trabalhando agora, ${e.totais.disponiveis} disponíveis.`]; for (const [n, l] of g) { s.push('', `${n}:`); for (const a of l) s.push(`  ${a.nome.padEnd(16)} ${a.agora ? `${a.agora.status}: ${a.agora.id} ${a.agora.titulo}` : 'disponível'} | concluídas ${a.concluidas}, pendentes ${a.pendentes}, recusas ${a.recusas}${a.falhas ? `, falhas ${a.falhas}` : ''} | ${a.area}`); } return s.join('\n');
}
export function textoStatus(e = coleta()) {
  const t = e.totais; const u = e.testes.ultimo; const v = e.versao; const m = e.monitor; const pior = [...e.tarefas].filter((x) => x.status === 'PENDENTE' || ATIVOS.includes(x.status)).sort((a, b) => PRIORIDADES.indexOf(a.prioridade) - PRIORIDADES.indexOf(b.prioridade));
  return [`Versão no projeto: ${v.versao || 'sem número'}; publicadas: ${v.marcas?.join(', ') || 'nenhuma marcada'}; estável: ${v.estavel ?? 'ainda não existe'}${v.commitsDepoisDaEstavel ? `, com ${v.commitsDepoisDaEstavel} mudança(s) depois dela` : ''}.`,
    `Histórico: ${v.semGuardar ?? '?'} arquivo(s) mudados sem guardar, ${v.semEnviar ?? '?'} mudança(s) sem enviar.`,
    u ? `Último portão: ${u.aprovado ? 'APROVADO' : 'RECUSADO'} em ${legivel(u.quando)}, ${u.passou} passaram e ${u.falhou} falharam (${u.portao}).` : 'Portão: nenhum registrado.', e.testes.valido ? 'Nada do jogo mudou depois dele.' : `Agora: ${e.testes.porque}.`,
    ...(u && !u.aprovado ? u.falhas.map((f) => `  falhou: ${f.teste} ${f.mapa}`) : []),
    `Tarefas: ${t.pendentes} pendentes, ${t.andamento} em andamento, ${t.concluidas} concluídas, ${t.falharam} que falharam; ${t.erros} abertas por erro encontrado.`, ...pior.slice(0, 6).map((x) => `  ${x.id} ${x.status} ${x.prioridade} ${x.agente || 'sem agente'}: ${x.titulo}`),
    m ? `Monitor: última passada em ${legivel(m.quando)}, ${m.problemas.length} problema(s).${m.problemas.slice(0, 5).map((p) => `\n  ${p.area}: ${p.titulo}`).join('')}` : 'Monitor: ainda não passou nesta máquina.',
    `Integrações: ${m?.integracoes?.map((i) => `${i.nome}: ${i.ok === null ? 'não medido' : i.ok ? 'funcionando' : 'com problema'}${i.detalhe ? ` (${i.detalhe})` : ''}`).join('; ') || 'não medidas'}.`, `Automações: ganchos ${e.ganchos.join(', ') || 'nenhum'}; comandos ${e.skills.map((s) => `/${s}`).join(' ')}.`].join('\n');
}
export function textoRelatorio(e = coleta(), dias = 7) {
  const de = new Date(Date.now() - dias * 864e5).toISOString(); const T = e.tarefas.filter((t) => t.atualizada >= de); const f = T.filter((t) => t.status === 'CONCLUÍDA'); const P = e.testes.portoes.filter((p) => p.quando >= de); const D = e.desempenho.filter((d) => d.quando >= de);
  const des = ['serra', 'pantanal', 'savana'].map((m) => { const l = D.filter((d) => d.mapa === m); if (!l.length) return null; const a = l[0]; const b = l.at(-1); return `- ${m}: ${b.quadro_ms} ms de lógica por quadro junto do rebanho, mapa aberto em ${b.abrir_s} s, ${b.memoria_mb} MB de memória${l.length > 1 ? ` (a primeira medida do período: ${a.quadro_ms} ms, ${a.abrir_s} s, ${a.memoria_mb} MB)` : ''}`; }).filter(Boolean);
  return [`# Relatório da equipe, ${legivel(e.quando)}`, '', `Período: últimos ${dias} dias.`, '', '## Feito', ...(f.length ? f.map((t) => `- ${t.id} ${t.titulo} (\`${t.agente}\`, ${t.testes} prova(s)${t.recusas ? `, recusada ${t.recusas} vez(es) antes` : ''}): ${t.resultado.split('\n')[0]}`) : ['- nenhuma tarefa concluída no período']), '', '## Em aberto', ...(e.tarefas.filter(aberta).length ? e.tarefas.filter(aberta).map((t) => `- ${t.id} ${t.status} (${t.prioridade.toLowerCase()}, \`${t.agente || 'sem agente'}\`): ${t.titulo}`) : ['- nada']), ...(e.totais.falharam ? ['', '## Não deu certo', ...e.tarefas.filter((t) => t.status === 'FALHOU').map((t) => `- ${t.id} ${t.titulo}: ${t.resultado}`)] : []),
    '', '## Testes', ...(P.length ? P.map((p) => `- ${legivel(p.quando)}: ${p.aprovado ? 'aprovado' : 'recusado'} (${p.nivel}), ${p.passou} passaram, ${p.falhou} falharam${p.falhas.length ? `: ${p.falhas.map((x) => `${x.teste} ${x.mapa}`.trim()).join(', ')}` : ''}`) : ['- nenhum portão no período']), '', '## Desempenho', ...(des.length ? des : ['- não medido no período']), '- Quadros por segundo em placa de vídeo, som e Windows de verdade não são medidos aqui.',
    '', '## Mudanças enviadas', ...(e.historico.filter((h) => h.quando >= de).map((h) => `- ${h.hash} ${h.oque}`)), '', '## Integrações', ...(e.monitor?.integracoes?.map((i) => `- ${i.nome}: ${i.ok === null ? 'não medido' : i.ok ? 'funcionando' : 'com problema'}${i.detalhe ? `, ${i.detalhe}` : ''}`) ?? ['- não medidas']), ''].join('\n');
}
if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2)); const c = o._[0] ?? 'status';
  if (c === 'json') console.log(JSON.stringify(coleta())); else if (c === 'equipe') console.log(textoEquipe()); else if (c === 'relatorio') {
    const t = textoRelatorio(coleta(), Number(o.dias) || 7); console.log(t); if (o.grava) { const f = path.join(RELATORIOS, `relatorio_${carimbo()}.md`); grava(f, t); console.log(`gravado em ${path.relative(RAIZ, f)}`); }
  } else if (c === 'arquitetura') { const t = textoArquitetura(); if (o.grava) { grava(ARQUITETURA_MD, t); console.log(`gravado em ${path.relative(RAIZ, ARQUITETURA_MD)}`); } else console.log(t); } else console.log(textoStatus());
}
