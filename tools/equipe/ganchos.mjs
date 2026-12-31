#!/usr/bin/env node
// Ganchos do Claude Code (.claude/settings.json chama este arquivo). Só leem, anotam e avisam; nenhum apaga, envia ou roda o jogo.
// Se algo aqui der errado, o trabalho continua: o erro vai para equipe/estado/ganchos.log.
import fs from 'node:fs';
import path from 'node:path';
import { RAIZ, ESTADO, agora, legivel, roda, git, cabecalho, agentes, temChave, principal } from './base.mjs';
import { todas, pulso, chocam, ATIVOS, proximas } from './fila.mjs';
import { historico, portaoValido, DO_JOGO } from './resultados.mjs';
import { ultimoPonto, arvoreAtual } from './versao.mjs';

/** Separa um comando de shell em comandos simples, respeitando aspas e pulando o texto dos heredocs. */
export function comandos(txt) {
  const s = txt.replace(/<<-?\s*(['"]?)(\w+)\1([^\n]*)\n[\s\S]*?\n[ \t]*\2(?=\n|$)/g, '$3'); const out = []; let p = []; let w = ''; let tem = false; let asp = '';
  const palavra = () => { if (tem) p.push(w); w = ''; tem = false; }; const fecha = () => { palavra(); if (p.length) out.push(p); p = []; };
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (asp) { if (c === asp) asp = ''; else if (c === '\\' && asp === '"' && i + 1 < s.length) w += s[++i]; else w += c; continue; }
    if (c === '"' || c === "'") { asp = c; tem = true; } else if (c === '\\' && i + 1 < s.length) { i++; if (s[i] !== '\n') { w += s[i]; tem = true; } } else if (/[ \t]/.test(c)) palavra();
    else if (/[\n;&|(){}]/.test(c)) fecha(); else { w += c; tem = true; }
  }
  fecha(); return out.map(semPrefixo).filter((x) => x.length);
}
function semPrefixo(p) {
  let i = 0;
  while (i < p.length) {
    if (/^[A-Za-z_]\w*=/.test(p[i]) || ['env', 'sudo', 'nohup', 'setsid', 'time', 'exec', 'command', 'then', 'do', 'else', 'if', 'while', '!'].includes(p[i])) i++;
    else if (p[i] === 'timeout' || p[i] === 'nice') { i++; while (i < p.length && (p[i].startsWith('-') || /^\d+[smh]?$/.test(p[i]))) i++; } else break;
  }
  return p.slice(i);
}

const GERADO = ['.godot', 'build/partes', 'build/envio', 'equipe/estado'];
function apaga(p, cwd) {
  if (p[0] !== 'rm' || !p.some((a) => /^-[a-zA-Z]*[rR]/.test(a) || a === '--recursive')) return '';
  for (const a of p.slice(1).filter((x) => !x.startsWith('-') && !x.includes('$'))) {
    const abs = real(path.resolve(cwd, a.replace(/^~(?=\/|$)/, process.env.HOME || '~'))); const raiz = real(RAIZ); const rel = path.relative(raiz, abs).replace(/\\/g, '/');
    if (rel === '' || !path.relative(abs, raiz).startsWith('..')) return `isso apagaria o projeto inteiro (${a})`;
    if (rel === 'equipe/copias' || rel.startsWith('equipe/copias/')) return `"${rel}" são as cópias de segurança: só o dono manda apagar`;
    if (!rel.startsWith('..') && !GERADO.some((g) => rel === g || rel.startsWith(`${g}/`)) && !/(^|\/)__pycache__$/.test(rel)) return `"${rel}" faz parte do projeto. Tire com git rm, que dá para desfazer, ou peça ao dono`;
  }
  return '';
}
function doGit(p, cwd) {
  if (p[0] !== 'git') return ''; let i = 1; let dir = cwd;
  while (i < p.length && p[i].startsWith('-')) { if (p[i] === '-C') dir = path.resolve(cwd, p[i + 1] ?? '.'); i += ['-C', '-c', '--git-dir', '--work-tree'].includes(p[i]) ? 2 : 1; }
  const topo = fs.existsSync(dir) ? roda('git', ['rev-parse', '--show-toplevel'], { cwd: dir }).saida : ''; if (!topo || fs.realpathSync(topo) !== fs.realpathSync(RAIZ)) return '';      // outro repositório não é assunto daqui
  const sub = p[i]; const a = p.slice(i + 1); const tem = (...x) => a.some((y) => x.includes(y)); const curta = (l) => a.some((y) => new RegExp(`^-[a-zA-Z]*${l}`).test(y));
  if (sub === 'push') {
    if (tem('--dry-run', '-n')) return '';
    if (tem('--force', '--force-with-lease', '--mirror') || curta('f') || a.some((y) => y.startsWith('--force') || /^\+/.test(y))) return 'envio forçado apaga histórico que outras sessões usam. Traga as mudanças com git pull --rebase e envie normalmente';
    if (tem('--delete', '-d') || a.some((y) => /^:\S/.test(y))) return 'apagar ramo ou marca no repositório do dono precisa da autorização dele';
    const alvo = a.filter((y) => !y.startsWith('-')).slice(1).map((y) => y.split(':').pop().replace('refs/heads/', '')); const ramo = git('branch', '--show-current').saida;
    if (alvo.includes('main') || alvo.includes('estavel') || (alvo.includes('HEAD') || !alvo.length) && ['main', 'estavel'].includes(ramo)) {
      const mudou = git('diff', '--name-only', 'origin/main', 'HEAD', '--', ...DO_JOGO); if (mudou.ok && !mudou.saida) return '';
      const v = portaoValido(); if (!v.ok) return `o envio leva mudança do jogo sem portão aprovado: ${v.porque}. Rode equipe/portao.sh tudo "o que mudou"`;
    }
    return '';
  }
  const limpa = sub === 'clean' && (curta('f') || tem('--force')) && !(curta('n') || tem('--dry-run'));
  if (limpa && (curta('x') || curta('X'))) return 'isso apaga também o que o repositório ignora: as cópias de segurança, o jogo já gerado e meia hora de importação. Sem o -x, só sai arquivo solto';
  if (sub === 'stash' && tem('drop', 'clear')) return 'isso joga fora trabalho guardado. Traga de volta com git stash pop, ou peça ao dono';
  const perde = sub === 'reset' && tem('--hard') || limpa || sub === 'checkout' && (tem('.') || curta('f') || tem('--force')) || sub === 'restore' && tem('.', ':/') && !tem('--staged');
  if (perde && git('status', '--porcelain').saida && ultimoPonto()?.arvore !== arvoreAtual()) return 'isso joga fora mudanças que não estão guardadas. Antes, rode node tools/equipe/versao.mjs ponto "motivo"';
  if (sub === 'branch' && (curta('D') || tem('--delete')) || sub === 'tag' && (curta('d') || tem('--delete')) || sub === 'filter-branch' || sub === 'update-ref' && tem('-d')) return 'apagar ramo, marca ou histórico precisa da autorização do dono';
  return '';
}

const daEquipe = (e) => e.agent_type && agentes().some((a) => a.nome === e.agent_type);
export function tarefaDe(e, T = todas()) {
  const v = T.filter((t) => ATIVOS.includes(t.status));
  return v.find((t) => e.agent_id && t.agente_id === e.agent_id) ?? v.filter((t) => t.status === 'EM EXECUÇÃO' && !t.agente_id && t.agente === (e.agent_type || 'principal')).at(-1) ?? null;
}
/** Caminho dentro do projeto, mesmo quando se chega nele por um atalho de pasta. */
const real = (p) => { try { return fs.realpathSync(p); } catch { const d = path.dirname(p); return d === p ? p : path.join(real(d), path.basename(p)); } };
const relativo = (f) => { if (!f) return null; const r = path.relative(real(RAIZ), real(path.resolve(f))).replace(/\\/g, '/'); return r && !r.startsWith('..') ? r : null; };

/** Antes de uma operação sensível. Devolve o motivo da recusa, ou vazio. */
export function antes(e) {
  const i = e.tool_input ?? {}; const cwd = e.cwd && fs.existsSync(e.cwd) ? e.cwd : RAIZ;
  if (e.tool_name === 'Bash') {
    if (temChave(i.command ?? '')) return 'há uma chave de acesso escrita no comando. Chave fica nas configurações do ambiente, nunca em comando nem em arquivo';
    for (const p of comandos(i.command ?? '')) { const r = apaga(p, cwd) || doGit(p, cwd); if (r) return r; } return '';
  }
  const rel = relativo(i.file_path ?? i.notebook_path); if (!rel) return '';
  if (temChave([i.content, i.new_string, i.new_source].filter(Boolean).join('\n'))) return 'há uma chave de acesso no texto. O repositório é público: chave fica nas configurações do ambiente';
  if (/^\.git\//.test(rel) || /^\.godot\//.test(rel)) return `${rel} é gerado; não se edita à mão`;
  if (/^equipe\/(tarefas\/T-\d+\.json|fila\.md)$/.test(rel)) return 'a fila só muda por node tools/equipe/fila.mjs, que confere estado, repetição e arquivos';
  const T = todas(); const minha = tarefaDe(e, T); const outra = T.find((t) => t.id !== minha?.id && ATIVOS.includes(t.status) && t.status !== 'EM ANÁLISE' && t.reserva.some((r) => chocam(r, rel)));
  return outra && !(minha && minha.reserva.some((r) => chocam(r, rel))) ? `${rel} está reservado para ${outra.id} (${outra.agente}): ${outra.titulo}. Espere ela terminar, ou combine com quem conduz a rodada` : '';
}

/** Depois de um arquivo mudar: anota na tarefa e faz a checagem rápida daquele tipo de arquivo. */
export function depois(e) {
  const rel = relativo(e.tool_input?.file_path); if (!rel) return ''; const abs = path.join(RAIZ, rel); if (!fs.existsSync(abs)) return '';
  const t = tarefaDe(e); if (t) pulso(t.id, [rel], e.agent_id ?? null);
  const txt = () => fs.readFileSync(abs, 'utf8');
  if (rel.endsWith('.gd')) {
    const mistura = txt().split('\n').findIndex((l) => /^\t* +\t|^ {2,}\S/.test(l) && !/^\s*#/.test(l)); if (mistura >= 0) return `${rel}:${mistura + 1}: linha começa com espaço; o projeto usa só tabulação`;
    const r = roda('python3', ['tools/testes/liga.py']); const l = r.saida.split('\n').filter((x) => x.includes(path.basename(rel))); if (l.length) return `tools/testes/liga.py acusa em ${rel}:\n${l.slice(0, 5).join('\n')}`;
  } else if (/\.(mjs|cjs)$/.test(rel)) { const r = roda(process.execPath, ['--check', abs]); if (!r.ok) return r.erro.split('\n').slice(0, 6).join('\n'); } else if (rel.endsWith('.json')) { try { JSON.parse(txt()); } catch (x) { return `${rel} não é um JSON válido: ${x.message}`; } } else if (rel.endsWith('.sh')) { const r = roda('bash', ['-n', abs]); if (!r.ok) return r.erro.split('\n').slice(0, 4).join('\n'); } else if (/^\.claude\/(agents\/.+|skills\/.+\/SKILL)\.md$/.test(rel)) { const { dados } = cabecalho(txt()); if (!dados?.description || rel.includes('/agents/') && !dados.name) return `${rel}: o cabeçalho precisa começar na primeira linha e ter ${rel.includes('/agents/') ? 'name e ' : ''}description, senão o Claude Code não carrega o arquivo`; }
  return '';
}

/** A última bateria ou portão que o comando executa: { portao, nivel }, com nivel vazio quando os nomes vêm de variável. Quem só lê ou procura no arquivo devolve null. */
export function bateriaRodada(c) {
  const m = [...c.matchAll(/(?:^|[;&|({\n]|\b(?:do|then|else|time)\b)\s*(?:[A-Za-z_]\w*=\S*\s+)*(?:timeout\s+(?:-\S+\s+)*\d+\w?\s+)?(?:bash\s+)?(?:[^\s'";&|()=]*\/)?(rodar|portao)\.sh(?![\w.])([^\n;&|)>]*)/g)].at(-1); if (!m) return null;
  const portao = m[1] === 'portao'; const n = m[2].replace(/\s\d$/, '').trim().split(/\s+/).filter(Boolean); if (n.some((x) => /[$`]/.test(x))) return { portao, nivel: '' };
  return { portao, nivel: portao ? n[0] ?? 'rapido' : n.join('+') || 'rapido' };
}

/** Depois de um comando: liga o agente à tarefa que ele começou e resume o teste que acabou de rodar. */
export function testes(e) {
  const c = e.tool_input?.command ?? ''; const com = c.match(/fila\.mjs\s+comecar\s+(T-\d+)/); if (com) pulso(com[1], [], e.agent_id ?? null); else { const t = tarefaDe(e); if (t && Date.now() - Date.parse(t.pulso ?? 0) > 60000) pulso(t.id, [], e.agent_id ?? null); }
  const q = bateriaRodada(c); if (!q || e.tool_input?.run_in_background) return '';
  const l = historico().at(-1); if (!l || Date.now() - Date.parse(l.quando) > 90000 || q.portao !== Boolean(l.portao) || q.nivel && q.nivel !== l.nivel) return '';
  if (!l.falhou) return `Teste registrado: ${l.passou} passaram, nenhum falhou.`;
  return `Teste registrado: ${l.passou} passaram, ${l.falhou} falharam (${l.falhas.slice(0, 5).map((f) => `${f.teste} ${f.mapa}`.trim()).join(', ')}). Teste vermelho não se esconde: descubra se a culpa é do jogo ou do teste antes de seguir.`;
}

/** Quando um agente termina: não deixa sair com a tarefa aberta e sem entrega. */
export function fim(e) {
  if (e.stop_hook_active || !daEquipe(e)) return ''; const t = todas().find((x) => x.agente_id && x.agente_id === e.agent_id && x.status === 'EM EXECUÇÃO'); if (!t) return '';
  return `A tarefa ${t.id} ainda está EM EXECUÇÃO. Antes de encerrar, use um destes: node tools/equipe/fila.mjs entregar ${t.id} --resultado "o que mudou" --teste "comando: resultado"; ou, se não deu, node tools/equipe/fila.mjs falhou ${t.id} --motivo "o que impediu".`;
}

/** No começo da conversa: o estado da equipe em poucas linhas. */
export function inicio() {
  const T = todas(); const n = (s) => T.filter((t) => t.status === s).length; const p = proximas(2, T); const l = historico().filter((x) => x.portao).at(-1); const v = portaoValido();
  const parada = T.filter((t) => ATIVOS.includes(t.status) && Date.now() - Date.parse(t.pulso ?? t.atualizada) > 45 * 60000);
  const s = [`Equipe do Rastro Selvagem: ${agentes().length} agentes. Fila: ${n('PENDENTE')} pendentes, ${T.filter((t) => ATIVOS.includes(t.status)).length} em andamento, ${n('CONCLUÍDA')} concluídas, ${n('FALHOU')} que falharam.`];
  if (parada.length) s.push(`Interrompidas, sem sinal há mais de 45 minutos: ${parada.map((t) => `${t.id} (${t.titulo})`).join('; ')}. Devolva à fila com: node tools/equipe/fila.mjs recuperar`);
  if (p.escolhidas.length) s.push(`Próximas: ${p.escolhidas.map((t) => `${t.id} ${t.titulo}`).join('; ')}.`);
  s.push(l ? `Último portão: ${l.aprovado ? 'aprovado' : 'recusado'} em ${legivel(l.quando)} (${l.passou} passaram, ${l.falhou} falharam).${v.ok ? '' : ` Agora: ${v.porque}.`}` : 'Nenhum portão registrado ainda.');
  if (!fs.existsSync(path.join(RAIZ, '.godot'))) s.push('Máquina nova: rode tools/prepara_maquina.sh antes de testar.');
  s.push('Comandos: /equipe, /status, /desenvolver, /auditoria, /testar, /otimizar, /relatorio, /3d, /backup, /publicar.'); return s.join('\n');
}

function anota(oque, x) { try { fs.mkdirSync(ESTADO, { recursive: true }); fs.appendFileSync(path.join(ESTADO, 'ganchos.log'), `${agora()} ${oque}: ${x}\n`); } catch { /* nem o registro pode atrapalhar */ } }
export function responde(evento, e) {
  const J = (o) => JSON.stringify(o); let r;
  switch (evento) {
    case 'inicio': return inicio();
    case 'antes': r = antes(e); if (r) anota('recusado', `${e.agent_type || 'principal'} ${e.tool_name}: ${r}`); return r ? J({ hookSpecificOutput: { hookEventName: 'PreToolUse', permissionDecision: 'deny', permissionDecisionReason: `Equipe: ${r}.` } }) : '';
    case 'depois': r = depois(e); return r ? J({ decision: 'block', reason: r }) : '';
    case 'testes': r = testes(e); return r ? J({ hookSpecificOutput: { hookEventName: 'PostToolUse', additionalContext: r } }) : '';
    case 'fim': r = fim(e); if (r) anota('segurou', `${e.agent_type}: ${r.slice(0, 60)}`); return r ? J({ decision: 'block', reason: r }) : '';
    default: return '';
  }
}
if (principal(import.meta.url)) {
  const ev = process.argv[2];
  try { let e = {}; if (!process.stdin.isTTY) { const s = fs.readFileSync(0, 'utf8'); if (s.trim()) e = JSON.parse(s); } const r = responde(ev, e); if (r) process.stdout.write(r); } catch (x) { anota(`erro em ${ev}`, x.stack); }
}
