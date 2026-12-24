#!/usr/bin/env node
// Vigia do jogo. Lê registros, mede, confere integrações, escreve relatório e abre tarefa para cada problema. Não precisa de conversa aberta.
// Uso: monitor.mjs passa [--rapido] [--sem-tarefas]   mede [--mapa serra]   servico [--cada 60]   situacao   parar
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { RAIZ, ESTADO, RELATORIOS, agora, legivel, leJson, gravaJson, acrescenta, leLinhas, grava, roda, git, temGit, argumentos, motivos, comProxy, principal } from './base.mjs';
import { nova, todas, conferir, recuperar } from './fila.mjs';
import { interpreta, registra } from './resultados.mjs';
import { DESEMPENHO, ULTIMO } from './estado.mjs';

const PID = path.join(ESTADO, 'monitor.json');
const MAPAS = ['serra', 'pantanal', 'savana'];
/** Avisos do Godot que já se provou que não afetam o jogo: faltam placa de som e de vídeo nesta máquina, ou só aparecem ao fechar. */
const CONHECIDOS = /still in use at exit|ObjectDB instances? (were )?leaked|audio|WASAPI|ALSA|PulseAudio|Pages in use exist at exit|RID allocations? of type|Blocked by|V-Sync|vkCreate|No suitable display/i;

/** Defeitos dentro de um registro do Godot, com quantas vezes cada um apareceu. */
export function leRegistro(texto) {
  const m = new Map(); const l = texto.split(/\r?\n/);
  l.forEach((x, i) => {
    const t = x.match(/^\s*(SCRIPT ERROR|USER ERROR|ERROR|USER SCRIPT ERROR|CrashHandlerException|handle_crash)\b:?\s*(.*)$/); if (!t || CONHECIDOS.test(x)) return;
    const onde = (l.slice(i + 1, i + 4).join(' ').match(/\(?(res:\/\/[^\s()]+:\d+)\)?/) ?? [])[1] ?? ''; const k = `${t[1]}: ${t[2].replace(/0x[0-9a-f]+|\d{4,}/gi, '#').slice(0, 160)}${onde ? ` em ${onde}` : ''}`; const v = m.get(k) ?? { oque: k, grave: /SCRIPT|crash/i.test(t[1]), vezes: 0 }; v.vezes += 1; m.set(k, v);
  });
  return [...m.values()].sort((a, b) => b.grave - a.grave || b.vezes - a.vezes);
}

/** Abre um mapa sem janela, medindo tempo, memória e custo por quadro. */
export async function mede(mapa) {
  const t0 = Date.now(); let pico = 0; let texto = ''; const p = spawn('godot', ['--headless', '--fixed-fps', '60', '--path', RAIZ, '-s', path.join(RAIZ, 'tools/testes/t10.gd'), '--', '--janela', '--teste', `--perfil=vigia_${mapa}`, `--mapa=${mapa}`], { stdio: ['ignore', 'pipe', 'pipe'] });
  p.stdout.on('data', (d) => { texto += d; }); p.stderr.on('data', (d) => { texto += d; });
  const olho = setInterval(() => { try { const m = fs.readFileSync(`/proc/${p.pid}/status`, 'utf8').match(/VmHWM:\s+(\d+)/); if (m) pico = Math.max(pico, Number(m[1]) / 1024); } catch { /* fora do Linux não há /proc: memória fica como não medida */ } }, 200);
  const cod = await new Promise((r) => { const f = setTimeout(() => p.kill('SIGKILL'), 150000); p.on('error', () => { clearTimeout(f); r(-1); }); p.on('close', (c) => { clearTimeout(f); r(c); }); }); clearInterval(olho);
  const abrir = texto.match(/mapa aberto: \w+ em ([\d.]+) s/); const reb = texto.match(/perto de \d+ bichos\s+média ([\d.]+) ms/);
  return { quando: agora(), mapa, codigo: cod, abrir_s: abrir ? Number(abrir[1]) : null, quadro_ms: reb ? Number(reb[1]) : null, memoria_mb: pico ? Math.round(pico) : null, segundos: Math.round((Date.now() - t0) / 1000), nucleos: os.cpus().length, erros: leRegistro(texto).filter((e) => e.grave).length, texto };
}
/** Piorou de verdade? Compara com a mediana das medidas anteriores na mesma quantidade de núcleos, com folga para a variação normal. */
export function piorou(novo, antes) {
  const l = antes.filter((x) => x.mapa === novo.mapa && x.nucleos === novo.nucleos).slice(-9); if (l.length < 3) return []; const med = (k) => { const v = l.map((x) => x[k]).filter(Number.isFinite).sort((a, b) => a - b); return v.length >= 3 ? v[Math.floor(v.length / 2)] : null; };
  return [['quadro_ms', 'custo por quadro', 1.4, 0.4, 'ms'], ['abrir_s', 'tempo de abrir o mapa', 1.8, 2, 's'], ['memoria_mb', 'memória', 1.2, 150, 'MB']].flatMap(([k, nome, vezes, folga, un]) => { const m = med(k); return m !== null && Number.isFinite(novo[k]) && novo[k] > m * vezes && novo[k] > m + folga ? [{ nome, de: m, para: novo[k], un }] : []; });
}

function registros() {
  const casa = os.homedir(); const l = [path.join(ESTADO, 'registros'), path.join(process.env.XDG_DATA_HOME || path.join(casa, '.local/share'), 'godot/app_userdata/Rastro Selvagem/logs'), process.env.APPDATA && path.join(process.env.APPDATA, 'Godot/app_userdata/Rastro Selvagem/logs')].filter((d) => d && fs.existsSync(d));
  return l.flatMap((d) => fs.readdirSync(d).filter((f) => /\.(log|txt)$/i.test(f)).map((f) => ({ f: path.join(d, f), nome: f, meu: d.startsWith(ESTADO) })));
}
async function integracoes() {
  const s = []; const poe = (nome, ok, detalhe = '') => s.push({ nome, ok, detalhe });
  if (temGit()) { const r = roda('git', ['ls-remote', '--heads', 'origin', 'main'], { timeout: 20000 }); poe('GitHub', r.ok, r.ok ? (r.saida.startsWith(git('rev-parse', 'HEAD').saida) ? 'igual a esta pasta' : 'diferente desta pasta') : r.erro.split('\n')[0].slice(0, 120)); } else poe('GitHub', null, 'esta pasta não é um repositório');
  const y = path.join(RAIZ, '.github/workflows/vigia.yml'); if (!fs.existsSync(y)) poe('Vigia na nuvem', null, 'não configurado'); else { const u = temGit() ? git('remote', 'get-url', 'origin').saida.match(/github\.com[/:]([^/]+\/[^/.]+)/)?.[1] : ''; try { const r = await fetch(`https://api.github.com/repos/${u}/actions/workflows/vigia.yml/runs?per_page=1`, { headers: { 'user-agent': 'node', accept: 'application/vnd.github+json' }, signal: AbortSignal.timeout(15000) }); const j = await r.json(); const w = j.workflow_runs?.[0]; if (!r.ok) poe('Vigia na nuvem', null, `o GitHub respondeu ${r.status}`); else if (!w) poe('Vigia na nuvem', null, 'ainda não rodou'); else poe('Vigia na nuvem', w.status !== 'completed' ? null : w.conclusion === 'success', w.status !== 'completed' ? 'rodando agora' : `${w.conclusion === 'success' ? 'passou' : w.conclusion} em ${legivel(w.updated_at)}`); } catch (e) { poe('Vigia na nuvem', null, `sem resposta: ${motivos(e).slice(0, 80)}`); } }
  try { const { estado } = await import('./meshy.mjs'); const m = await estado(); poe('Meshy', m.acesso || m.conexao ? true : null, m.acesso ? `${m.creditos} créditos` : m.conexao ? `conexão do claude.ai respondeu em ${legivel(m.conexao)}` : 'sem acesso configurado'); } catch (e) { poe('Meshy', null, e.message.slice(0, 80)); }
  const v = roda('godot', ['--version']); poe('Godot', v.ok && v.saida.startsWith('4.6.3'), v.ok ? v.saida.split('.').slice(0, 3).join('.') : 'não instalado'); return s;
}

export async function passa({ rapido = false, tarefas = true } = {}) {
  const P = []; const acha = (area, titulo, descricao, op = {}) => P.push({ area, titulo, descricao, chave: op.chave ?? `monitor:${area}:${titulo}`, agente: op.agente ?? 'bugs', prioridade: op.prioridade ?? 'MÉDIA' });
  const R = { quando: agora(), rapido, problemas: P, registros: 0, testes: null, desempenho: [], integracoes: [] }; const godot = roda('godot', ['--version']).ok;
  // 1. scripts: o que o programa acusa sem abrir o jogo
  for (const [f, ag] of [['liga.py', 'codigo'], ['soltas.py', 'codigo']]) { const r = roda('python3', [`tools/testes/${f}`]); if (!/total 0\s*$/.test(r.saida)) acha('scripts', `${f} acusa problema`, (r.saida || r.erro).split('\n').slice(-6).join('\n'), { agente: ag, chave: `monitor:scripts:${f}` }); }
  // 2. testes, carregamento e desempenho, com o jogo rodando de verdade
  if (godot) {
    const dir = path.join(os.tmpdir(), 'rastro_vigia'); const r = spawnSync('bash', ['tools/testes/rodar.sh', ...(rapido ? ['t1'] : ['rapido'])], { cwd: RAIZ, encoding: 'utf8', env: { ...process.env, SAIDA: dir, PORTAO: '1' }, timeout: 1500000 }); const t = interpreta(r.stdout || ''); R.testes = { passou: t.filter((x) => x.ok).length, falhou: t.filter((x) => !x.ok).length }; registra(path.join(dir, 'resumo.txt'), rapido ? 't1' : 'vigia');
    for (const x of t.filter((y) => !y.ok)) acha('testes', `Teste ${x.nome}${x.mapa ? ` no mapa ${x.mapa}` : ''} falhou`, `Repetir: tools/testes/rodar.sh ${x.nome}\n${x.detalhes.join('\n')}`, { prioridade: 'ALTA', chave: `teste:${x.nome}${x.mapa ? `:${x.mapa}` : ''}` });
    const antes = leLinhas(DESEMPENHO); for (const m of rapido ? ['serra'] : MAPAS) {
      const d = await mede(m); const { texto, ...n } = d; R.desempenho.push(n); if (d.codigo !== 0 || d.abrir_s === null) acha('carregamento', `O mapa ${m} não abriu até o fim`, `Código de saída ${d.codigo}, ${d.segundos} s.\n${texto.split('\n').slice(-12).join('\n')}`, { prioridade: 'CRÍTICA' }); else acrescenta(DESEMPENHO, n);
      for (const w of piorou(d, antes)) acha('desempenho', `Piorou no mapa ${m}: ${w.nome}`, `De ${w.de} para ${w.para} ${w.un} (mediana das últimas medidas). Meça de novo com a máquina livre antes de mexer.`, { agente: 'otimizacao' });
    }
    // 3. registros: os da bateria, os do jogo nesta máquina e os que o dono mandou
    for (const f of fs.existsSync(dir) ? fs.readdirSync(dir).filter((x) => x.endsWith('.txt') && x !== 'resumo.txt') : []) for (const e of leRegistro(fs.readFileSync(path.join(dir, f), 'utf8')).filter((x) => x.grave)) acha('execução', e.oque.slice(0, 120), `${e.vezes} vez(es) em ${f}\n${e.oque}`, { agente: 'codigo', prioridade: 'ALTA' });
  } else acha('integração', 'O Godot não está instalado nesta máquina', 'Rode tools/prepara_maquina.sh. Sem ele, testes, carregamento e desempenho não foram medidos.', { agente: 'compatibilidade' });
  const vistos = leJson(path.join(ESTADO, 'registros_lidos.json'), {}); for (const r of registros()) { const s = fs.statSync(r.f); const k = `${s.size}:${Math.round(s.mtimeMs)}`; if (vistos[r.f] === k || s.size > 30e6) continue; vistos[r.f] = k; R.registros++; for (const e of leRegistro(fs.readFileSync(r.f, 'utf8')).slice(0, 10)) acha('registros', e.oque.slice(0, 120), `${e.vezes} vez(es) no registro ${r.nome}\n${e.oque}`, { agente: e.grave ? 'codigo' : 'bugs', prioridade: r.meu ? 'ALTA' : 'MÉDIA' }); } gravaJson(path.join(ESTADO, 'registros_lidos.json'), vistos);
  // 4. fila e integrações
  for (const e of conferir()) acha('fila', e, e, { agente: 'gerente' }); R.recuperadas = tarefas ? recuperar(90, 'monitor').map((t) => t.id) : []; R.integracoes = await integracoes(); for (const i of R.integracoes.filter((x) => x.ok === false)) acha('integração', `${i.nome} com problema`, i.detalhe, { agente: 'publicacao', prioridade: 'ALTA' });
  const u = new Map(); for (const p of P) if (!u.has(p.chave)) u.set(p.chave, p); R.problemas = [...u.values()];
  if (tarefas) for (const p of R.problemas) { const r = nova({ titulo: p.titulo.slice(0, 140), descricao: p.descricao, prioridade: p.prioridade, agente: p.agente, chave: p.chave, origem: 'monitor' }); p.tarefa = r.tarefa.id; p.repetida = r.repetida; }
  gravaJson(ULTIMO, R); if (R.problemas.length) grava(path.join(RELATORIOS, `vigia_${R.quando.slice(0, 16).replace('T', '_').replace(':', '')}.md`), emTexto(R)); return R;
}
export function emTexto(R) {
  return [`# Vigia, ${legivel(R.quando)}`, '', R.testes ? `Testes: ${R.testes.passou} passaram, ${R.testes.falhou} falharam.` : 'Testes: não rodaram.', ...R.desempenho.map((d) => `Mapa ${d.mapa}: aberto em ${d.abrir_s ?? 'não medido'} s, ${d.quadro_ms ?? 'não medido'} ms por quadro de lógica, ${d.memoria_mb ?? 'não medido'} MB de memória.`), `Registros novos lidos: ${R.registros}.`, ...(R.recuperadas?.length ? [`Tarefas interrompidas que voltaram para a fila: ${R.recuperadas.join(', ')}.`] : []), `Integrações: ${R.integracoes.map((i) => `${i.nome} ${i.ok === null ? 'não medido' : i.ok ? 'funcionando' : 'com problema'}${i.detalhe ? ` (${i.detalhe})` : ''}`).join('; ')}.`, '', R.problemas.length ? '## Problemas' : 'Nenhum problema encontrado.', ...R.problemas.map((p) => `- ${p.tarefa ? `**${p.tarefa}**${p.repetida ? ' (já estava na fila)' : ''} ` : ''}${p.area}: ${p.titulo}\n  ${p.descricao.split('\n').join('\n  ')}`), ''].join('\n');
}

/** O processo ainda roda? Um que já terminou e o sistema não recolheu (estado Z) conta como parado. */
const vivo = (pid) => { try { process.kill(pid, 0); } catch { return false; } try { return !/^\d+ \(.*\) Z/s.test(fs.readFileSync(`/proc/${pid}/stat`, 'utf8')); } catch { return true; } };
if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2)); const c = o._[0] ?? 'situacao';
  if (['passa', 'servico'].includes(c)) comProxy(import.meta.url);
  if (c === 'passa') { const R = await passa({ rapido: Boolean(o.rapido), tarefas: !o['sem-tarefas'] }); console.log(emTexto(R)); process.exit(R.problemas.length ? 1 : 0); } else if (c === 'mede') { for (const m of o.mapa ? [o.mapa] : MAPAS) { const { texto, ...d } = await mede(m); console.log(`${m}: aberto em ${d.abrir_s ?? 'não medido'} s, ${d.quadro_ms ?? 'não medido'} ms por quadro de lógica, ${d.memoria_mb ?? 'não medido'} MB, saída ${d.codigo}`); if (d.codigo === 0) acrescenta(DESEMPENHO, d); else console.log(texto.split('\n').slice(-6).join('\n')); } } else if (c === 'servico') {
    const j = leJson(PID); if (j && vivo(j.pid)) { console.log(`o serviço já está rodando (processo ${j.pid})`); process.exit(1); } const cada = Math.max(5, Number(o.cada) || 60); gravaJson(PID, { pid: process.pid, desde: agora(), cada });
    for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => { try { fs.rmSync(PID, { force: true }); } catch { /* já saiu */ } process.exit(0); });
    for (;;) { try { const R = await passa({ rapido: Boolean(o.rapido) }); console.log(`${legivel(R.quando)}: ${R.problemas.length} problema(s)`); } catch (e) { console.error(`${agora()} a passada parou: ${e.message}`); } await new Promise((r) => setTimeout(r, cada * 60000)); }
  } else if (c === 'parar') { const j = leJson(PID); if (!j || !vivo(j.pid)) console.log('o serviço não está rodando'); else { process.kill(j.pid, 'SIGTERM'); for (let i = 0; i < 30 && vivo(j.pid); i++) await new Promise((r) => setTimeout(r, 100)); console.log(vivo(j.pid) ? `serviço ${j.pid}: no meio de uma passada; sai quando ela terminar` : `serviço ${j.pid} parado`); } } else { const j = leJson(PID); const u = leJson(ULTIMO); console.log(`${j && vivo(j.pid) ? `serviço rodando desde ${legivel(j.desde)}, a cada ${j.cada} minutos` : 'serviço parado'}\n${u ? emTexto(u) : 'nenhuma passada ainda'}`); }
}
