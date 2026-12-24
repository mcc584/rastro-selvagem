#!/usr/bin/env node
// Confere a equipe e o projeto e diz o que está errado. Só lê; com --abre-tarefas, põe cada erro na fila.
import fs from 'node:fs';
import path from 'node:path';
import { RAIZ, agentes, skills, areas, cabecalho, leJson, roda, git, temGit, argumentos, principal } from './base.mjs';
import { conferir, emTexto, nova, caminho, chocam, todas } from './fila.mjs';
import { vazamentos, numeros } from './versao.mjs';
import { interpreta } from './resultados.mjs';
import { ARQUITETURA_MD, textoArquitetura } from './estado.mjs';

const SECOES = ['Especialidade', 'Como trabalhar', 'Limites', 'Pronto quando', 'Comunicação', 'Segurança'];
const FERRAMENTAS = ['Agent', 'Read', 'Glob', 'Grep', 'Bash', 'Edit', 'Write', 'NotebookEdit', 'Skill', 'WebSearch', 'WebFetch', 'mcp__meshy', 'mcp__Meshy'];
const EVENTOS = ['SessionStart', 'PreToolUse', 'PostToolUse', 'SubagentStop'];
export const COMANDOS = ['equipe', 'status', 'desenvolver', 'auditoria', 'testar', 'otimizar', 'relatorio', '3d', 'backup', 'publicar'];
const casa = (padrao, f) => (padrao.endsWith('/') ? f.startsWith(padrao) : padrao.includes('*') ? new RegExp(`^${padrao.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '[^/]*')}$`).test(f) : f === padrao);

/** Quem é o dono de um arquivo. O padrão mais específico ganha: um arquivo citado pelo nome vale mais do que a pasta dele. */
export function donoDe(f, A = areas()) {
  let m = null; for (const [nome, a] of Object.entries(A)) for (const p of a.arquivos) if (casa(p, f) && (!m || p.length > m.p.length)) m = { nome, p }; return m?.nome ?? '';
}
const arquivosDoJogo = () => {
  const l = []; const anda = (d) => { for (const e of fs.readdirSync(path.join(RAIZ, d), { withFileTypes: true })) { const p = `${d}/${e.name}`; if (e.isDirectory()) { if (!/^(\.|__pycache__)/.test(e.name) && !(d === 'build' && /^(partes|envio)$/.test(e.name))) anda(p); } else if (!/\.(uid|import|novo|pyc)$/.test(e.name) && e.name !== '.gdignore') l.push(p); } };
  for (const d of ['scripts', 'shaders', 'scenes', 'tools', 'assets']) if (fs.existsSync(path.join(RAIZ, d))) anda(d); return [...l, 'project.godot', 'export_presets.cfg'].filter((f) => fs.existsSync(path.join(RAIZ, f)));
};

export function audita() {
  const partes = []; const parte = (nome, faz) => { const erros = []; let nota = ''; try { nota = faz((m) => erros.push(m)) ?? ''; } catch (e) { erros.push(`a conferência parou: ${e.message}`); } partes.push({ nome, erros, nota }); };
  const A = areas(); const G = agentes(); const S = skills();
  parte('Agentes', (e) => {
    const vistos = new Set(); for (const a of G) {
      const n = path.basename(a.arquivo, '.md'); if (!a.dados) { e(`${a.arquivo}: sem cabeçalho`); continue; } if (a.nome !== n) e(`${a.arquivo}: o nome dentro dele é "${a.nome}"`); if (vistos.has(a.nome)) e(`dois agentes chamados ${a.nome}`); vistos.add(a.nome);
      if (a.descricao.length < 60) e(`${a.nome}: descrição curta demais para ser escolhido`); if (!/\bUse\b/.test(a.descricao)) e(`${a.nome}: a descrição não diz quando usar`); if (!a.ferramentas.length) e(`${a.nome}: sem ferramentas permitidas`); for (const f of a.ferramentas) if (!FERRAMENTAS.includes(f)) e(`${a.nome}: ferramenta desconhecida ${f}`);
      if (!/regras-da-equipe/.test(a.dados.skills ?? '')) e(`${a.nome}: não carrega as regras da equipe`); for (const s of SECOES) { const m = a.corpo.match(new RegExp(`^## ${s}\\n([\\s\\S]*?)(?=^## |$(?![\\s\\S]))`, 'm')); if (!m || m[1].trim().length < 20) e(`${a.nome}: falta a parte "${s}"`); } if (!A[a.nome]) e(`${a.nome}: não está em equipe/areas.json`);
    }
    for (const n of Object.keys(A)) if (!vistos.has(n)) e(`${n}: está em equipe/areas.json e não existe`); for (const a of G) for (const b of G) if (a.nome < b.nome && a.descricao === b.descricao) e(`${a.nome} e ${b.nome}: mesma descrição`); return `${G.length} agentes`;
  });
  parte('Donos dos arquivos', (e) => {
    const F = arquivosDoJogo(); const sem = F.filter((f) => !donoDe(f, A)); const pastas = new Map(); for (const f of sem) pastas.set(path.dirname(f), [...(pastas.get(path.dirname(f)) ?? []), path.basename(f)]); for (const [d, l] of pastas) e(`${d}/: sem dono: ${l.slice(0, 6).join(', ')}${l.length > 6 ? ` e mais ${l.length - 6}` : ''}`);
    const visto = new Map(); for (const [n, a] of Object.entries(A)) for (const p of a.arquivos) { if (visto.has(p)) e(`${p}: dois donos, ${visto.get(p)} e ${n}`); visto.set(p, n); } const provas = new Set(['redes', 'windows', ...fs.readdirSync(path.join(RAIZ, 'tools/testes')).filter((f) => f.endsWith('.gd')).map((f) => f.slice(0, -3))]); for (const [n, a] of Object.entries(A)) for (const t of a.testes) if (!provas.has(t)) e(`${n}: o teste "${t}" não existe`); return `${F.length} arquivos do jogo, todos com um dono só`;
  });
  parte('Comandos', (e) => {
    const n = S.map((s) => s.nome); for (const c of COMANDOS) if (!n.includes(c)) e(`falta o comando /${c}`); for (const s of S) { if (s.nome !== s.pasta) e(`${s.arquivo}: nome diferente da pasta`); if (!s.descricao) e(`${s.nome}: sem descrição`); for (const m of s.corpo.matchAll(/\b((?:tools|equipe)\/[\w./-]+\.(?:mjs|sh|py|gd))\b/g)) if (!fs.existsSync(path.join(RAIZ, m[1]))) e(`${s.nome}: cita ${m[1]}, que não existe`); }
    for (const a of G) for (const m of a.corpo.matchAll(/`(?:node |python3 )?((?:tools|equipe|scripts|build)\/[\w./-]+\.(?:mjs|sh|py|gd|txt|json|md))\b/g)) if (!fs.existsSync(path.join(RAIZ, m[1])) && m[1] !== 'equipe/design.md') e(`agente ${a.nome}: cita ${m[1]}, que não existe`); return `${S.length} skills: ${n.join(', ')}`;
  });
  parte('Ganchos', (e) => {
    const c = leJson(path.join(RAIZ, '.claude', 'settings.json')); if (!c) { e('.claude/settings.json não existe ou não é um JSON válido'); return ''; } for (const v of EVENTOS) if (!c.hooks?.[v]) e(`falta o evento ${v}`); let n = 0;
    for (const [ev, l] of Object.entries(c.hooks ?? {})) for (const g of l) for (const h of g.hooks ?? []) { n++; const f = (h.args ?? []).find((x) => x.includes('ganchos.mjs')); if (h.type !== 'command' || h.command !== 'node' || !f) e(`${ev}: comando fora do combinado (${h.command})`); else if (!fs.existsSync(path.join(RAIZ, f.replace(/^\$\{CLAUDE_PROJECT_DIR\}\//, '')))) e(`${ev}: arquivo não existe`); if (!(h.timeout > 0 && h.timeout <= 60)) e(`${ev}: sem limite de tempo razoável`); } return `${n} ganchos em ${Object.keys(c.hooks ?? {}).length} eventos`;
  });
  parte('Conexões', (e) => { const l = Object.entries(leJson(path.join(RAIZ, '.mcp.json'), {})?.mcpServers ?? {}); for (const [n, s] of l) if (/mcp\.meshy\./.test(s.url ?? '')) e(`.mcp.json declara ${n}: a entrada do projeto esconde a conexão do claude.ai, que é a que entra na conta do dono`); return `${l.length} servidores no projeto; o Meshy entra pela conexão do claude.ai`; });
  parte('Arquitetura do jogo', (e) => {
    const a = leJson(path.join(RAIZ, 'equipe', 'arquitetura.json')); if (!a?.camadas) { e('equipe/arquitetura.json não existe ou não é válido'); return ''; } const nomes = new Set(G.map((x) => x.nome)); const provas = new Set(['rede', 'internet', 'windows', ...fs.readdirSync(path.join(RAIZ, 'tools/testes')).filter((f) => f.endsWith('.gd')).map((f) => f.slice(0, -3))]); const B = a.camadas.flatMap((c) => c.blocos);
    for (const b of B) { if (!b.agentes.length) e(`${b.nome}: sem agente`); for (const x of b.agentes) if (!nomes.has(x)) e(`${b.nome}: o agente ${x} não existe`); for (const f of b.arquivos) if (!fs.existsSync(path.join(RAIZ, f))) e(`${b.nome}: ${f} não existe`); for (const t of b.testes) if (!provas.has(t)) e(`${b.nome}: o teste ${t} não existe`); }
    const nos = new Set(B.flatMap((b) => b.arquivos)); const soltos = fs.readdirSync(path.join(RAIZ, 'scripts')).filter((f) => f.endsWith('.gd') && !f.startsWith('dev_') && !nos.has(`scripts/${f}`)); if (soltos.length) e(`fora do desenho: ${soltos.join(', ')}`);
    for (const f of nos) { const d = donoDe(f, A); if (d && !B.some((b) => b.arquivos.includes(f) && b.agentes.includes(d))) e(`${f}: o dono, ${d}, não aparece em nenhum bloco que usa o arquivo`); }
    if (!fs.existsSync(ARQUITETURA_MD) || fs.readFileSync(ARQUITETURA_MD, 'utf8') !== textoArquitetura()) e('equipe/arquitetura.md está atrasado: node tools/equipe/estado.mjs arquitetura --grava'); return `${a.camadas.length} camadas, ${B.length} blocos`;
  });
  parte('Fila de tarefas', (e) => { conferir().forEach(e); const l = path.join(RAIZ, 'equipe', 'fila.md'); if (!fs.existsSync(l) || fs.readFileSync(l, 'utf8') !== emTexto(todas())) e('equipe/fila.md não bate com as tarefas: node tools/equipe/fila.mjs recuperar escreve de novo'); return `${todas().length} tarefas`; });
  parte('Código', (e) => {
    const l = roda('python3', ['tools/testes/liga.py']); if (!/total 0\s*$/.test(l.saida)) e(`liga.py: ${l.saida.split('\n').slice(-3).join(' ') || l.erro.split('\n').at(-1)}`); const s = roda('python3', ['tools/testes/soltas.py']); if (!/total 0\s*$/.test(s.saida)) e(`soltas.py: ${s.saida.split('\n').slice(-4).join(' ') || s.erro.split('\n').at(-1)}`);
    let n = 0; for (const f of arquivosDoJogo().filter((x) => /^(scripts|tools\/testes)\/.*\.gd$/.test(x))) { n++; if (/\b(TODO|FIXME|XXX)\b/.test(fs.readFileSync(path.join(RAIZ, f), 'utf8'))) e(`${f}: tem parte marcada como por fazer`); } return `${n} scripts`;
  });
  parte('Segurança do repositório público', (e) => {
    if (!temGit()) return 'esta pasta não é um repositório'; const f = [...git('ls-files').saida.split('\n'), ...git('ls-files', '--others', '--exclude-standard').saida.split('\n')].filter(Boolean); vazamentos(f).slice(0, 12).forEach(e); for (const x of f) { const p = path.join(RAIZ, x); if (fs.existsSync(p) && fs.statSync(p).size > 50e6) e(`${x}: mais de 50 MB`); } if (/^(\.godot|build\/partes|build\/envio|equipe\/estado|equipe\/copias)\//m.test(git('ls-files').saida)) e('arquivo gerado dentro do repositório'); return `${f.length} arquivos conferidos`;
  });
  parte('Licenças', (e) => { const l = path.join(RAIZ, 'build', 'LICENCAS.txt'); if (!fs.existsSync(l) || fs.statSync(l).size < 500) e('build/LICENCAS.txt falta ou está vazio'); const fontes = fs.existsSync(path.join(RAIZ, 'assets/fonts')) ? fs.readdirSync(path.join(RAIZ, 'assets/fonts')).filter((f) => /\.(ttf|otf)$/.test(f)) : []; const t = fs.existsSync(l) ? fs.readFileSync(l, 'utf8').toLowerCase().replace(/[^a-z0-9]/g, '') : ''; for (const f of fontes) if (!t.includes(f.split(/[-_.]/)[0].toLowerCase())) e(`fonte ${f} sem licença anotada`); return 'origem do que veio de fora anotada'; });
  parte('Versão', (e) => { const n = numeros(); if (!n.jogo) e('project.godot sem número de versão'); if (!n.combinam) e(`números diferentes: project.godot ${n.jogo}, export_presets.cfg ${n.exe.join(', ')}`); const t = fs.existsSync(path.join(RAIZ, 'build/LEIA-ME.txt')) ? fs.readFileSync(path.join(RAIZ, 'build/LEIA-ME.txt'), 'utf8') : ''; if (n.jogo && !t.includes(n.jogo.replace(/\.0$/, ''))) e(`build/LEIA-ME.txt não fala da versão ${n.jogo}`); return n.jogo; });
  parte('Bateria de testes', (e) => { const r = fs.readFileSync(path.join(RAIZ, 'tools/testes/rodar.sh'), 'utf8'); const noTudo = new Set([...[...r.matchAll(/for t in ([^;$]+);/g)].flatMap((m) => m[1].trim().split(/\s+/)), ...[...r.matchAll(/echo "(\w+) (?:serra|pantanal|savana)"/g)].map((m) => m[1])]); for (const f of fs.readdirSync(path.join(RAIZ, 'tools/testes')).filter((x) => x.endsWith('.gd'))) { const t = f.slice(0, -3); const c = fs.readFileSync(path.join(RAIZ, 'tools/testes', f), 'utf8'); if (/certos/.test(c) && !noTudo.has(t) && !['base', 'mp', 'fim', 'todos'].includes(t)) e(`${t}.gd confere coisas e não está em nenhuma lista de rodar.sh`); } if (interpreta('PASSOU t1 serra (13 certos, 0 errados, 2.5 s, 4 s)')[0]?.certos !== 13) e('o leitor de resultados não entende mais o formato'); return `${noTudo.size} testes na lista`; });
  return partes;
}
if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2)); const P = audita(); const n = P.reduce((s, p) => s + p.erros.length, 0);
  if (o['abre-tarefas']) for (const p of P) for (const x of p.erros) nova({ titulo: `Auditoria: ${x}`.slice(0, 140), chave: `auditoria:${p.nome}:${x}`.slice(0, 90), descricao: x, prioridade: /Segurança/.test(p.nome) ? 'ALTA' : 'MÉDIA', agente: /Segurança|Licenças/.test(p.nome) ? 'seguranca' : /Agentes|Donos|Comandos|Ganchos/.test(p.nome) ? 'gerente' : /Versão/.test(p.nome) ? 'publicacao' : 'codigo', origem: 'auditoria' });
  if (o.json) console.log(JSON.stringify(P)); else { for (const p of P) { console.log(`${p.erros.length ? 'PROBLEMA' : 'certo   '}  ${p.nome}${p.erros.length ? '' : `: ${p.nota}`}`); for (const x of p.erros) console.log(`          - ${x}`); } console.log(n ? `${n} problema(s)` : 'auditoria sem problema'); } process.exit(n ? 1 : 0);
}
