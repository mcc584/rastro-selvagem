// O que todas as ferramentas da equipe usam: pastas, trava entre processos, gravação segura e leitura dos agentes.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

export const RAIZ = process.env.EQUIPE_RAIZ ? path.resolve(process.env.EQUIPE_RAIZ) : path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
export const EQUIPE = path.join(RAIZ, 'equipe');
export const TAREFAS = path.join(EQUIPE, 'tarefas');
export const ESTADO = path.join(EQUIPE, 'estado');      // só desta máquina, fora do repositório
export const RELATORIOS = path.join(EQUIPE, 'relatorios');
export const PORTOES = path.join(EQUIPE, 'testes.jsonl');

export const agora = () => new Date().toISOString().replace(/\.\d+Z$/, 'Z');
export const carimbo = (d = new Date()) => d.toISOString().slice(0, 16).replace('T', '_').replace(':', '');
export const legivel = (iso) => iso ? iso.replace('T', ' ').replace(/(:\d\d)Z$/, ' UTC') : 'sem data';
const dorme = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

/** Grava em um arquivo ao lado e troca de uma vez: quem lê nunca vê metade. */
export function grava(arq, texto) {
  fs.mkdirSync(path.dirname(arq), { recursive: true });
  const t = `${arq}.${process.pid}.novo`;
  fs.writeFileSync(t, texto); fs.renameSync(t, arq);
}
export const gravaJson = (arq, o) => grava(arq, JSON.stringify(o, null, '\t') + '\n');
export function leJson(arq, padrao = null) {
  try { return JSON.parse(fs.readFileSync(arq, 'utf8')); } catch { return padrao; }
}
export function acrescenta(arq, o) { fs.mkdirSync(path.dirname(arq), { recursive: true }); fs.appendFileSync(arq, JSON.stringify(o) + '\n'); }
export function leLinhas(arq) {
  if (!fs.existsSync(arq)) return [];
  return fs.readFileSync(arq, 'utf8').split('\n').filter(Boolean).flatMap((l) => { try { return [JSON.parse(l)]; } catch { return []; } });
}

/** Um processo de cada vez. Criar pasta é atômico em qualquer sistema; trava abandonada há mais de 20 s é retomada. */
export function comTrava(nome, faz) {
  const t = path.join(ESTADO, `${nome}.trava`); fs.mkdirSync(ESTADO, { recursive: true });
  const fim = Date.now() + 15000;
  for (;;) {
    try { fs.mkdirSync(t); break; } catch (e) {
      if (e.code !== 'EEXIST') throw e;
      let idade = 0; try { idade = Date.now() - fs.statSync(t).mtimeMs; } catch { continue; }
      if (idade > 20000) { try { fs.rmdirSync(t); } catch { /* outro processo já retomou */ } continue; }
      if (Date.now() > fim) throw new Error(`a trava "${nome}" está ocupada há 15 s`);
      dorme(15 + Math.random() * 25);
    }
  }
  try { return faz(); } finally { try { fs.rmdirSync(t); } catch { /* retomada por outro */ } }
}

/** Roda um programa sem passar pelo shell. */
export function roda(prog, args, op = {}) {
  const r = spawnSync(prog, args, { cwd: RAIZ, encoding: 'utf8', maxBuffer: 64 << 20, ...op });
  return { ok: r.status === 0, codigo: r.status, saida: (r.stdout || '').trimEnd(), erro: (r.stderr || (r.error ? String(r.error.message) : '')).trimEnd() };
}
export const git = (...a) => roda('git', a);
export const temGit = () => fs.existsSync(path.join(RAIZ, '.git'));

/** Chaves de verdade, pelo formato. Os nomes de exemplo usados nos textos do projeto não casam. */
const CHAVES = [/\bmsy_[A-Za-z0-9]{24,}/, /\bgh[pousr]_[A-Za-z0-9]{30,}/, /\bgithub_pat_[A-Za-z0-9_]{40,}/, /\bsk-[A-Za-z0-9_-]{32,}/, /\bAKIA[0-9A-Z]{16}\b/, /-----BEGIN [A-Z ]*PRIVATE KEY-----/];
export const temChave = (s) => CHAVES.some((r) => r.test(s));

/** Cabeçalho de um .md entre linhas "---": só pares chave: valor de uma linha, que é o que a equipe usa. */
export function cabecalho(texto) {
  const m = texto.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n?/); if (!m) return { dados: null, corpo: texto };
  const dados = {};
  for (const l of m[1].split(/\r?\n/)) {
    const p = l.match(/^([A-Za-z-]+):\s*(.*)$/); if (!p) continue;
    dados[p[1]] = p[2].replace(/^"(.*)"$/, '$1').replace(/\\"/g, '"');
  }
  return { dados, corpo: texto.slice(m[0].length) };
}
export function agentes() {
  const d = path.join(RAIZ, '.claude', 'agents'); if (!fs.existsSync(d)) return [];
  return fs.readdirSync(d).filter((f) => f.endsWith('.md')).sort().map((f) => {
    const texto = fs.readFileSync(path.join(d, f), 'utf8'); const { dados, corpo } = cabecalho(texto);
    return { arquivo: `.claude/agents/${f}`, nome: dados?.name ?? '', descricao: dados?.description ?? '', ferramentas: (dados?.tools ?? '').split(',').map((s) => s.trim()).filter(Boolean), dados, corpo };
  });
}
export function skills() {
  const d = path.join(RAIZ, '.claude', 'skills'); if (!fs.existsSync(d)) return [];
  return fs.readdirSync(d).sort().map((n) => path.join(d, n, 'SKILL.md')).filter((f) => fs.existsSync(f)).map((f) => {
    const { dados, corpo } = cabecalho(fs.readFileSync(f, 'utf8')); const nome = path.basename(path.dirname(f));
    return { arquivo: `.claude/skills/${nome}/SKILL.md`, nome: dados?.name ?? nome, pasta: nome, descricao: dados?.description ?? '', dados, corpo };
  });
}
export const areas = () => leJson(path.join(EQUIPE, 'areas.json'), {});

/** --opcao valor, --opcao=valor e --sim; o resto fica em _ */
export function argumentos(v) {
  const o = { _: [] };
  for (let i = 0; i < v.length; i++) {
    const a = v[i];
    if (!a.startsWith('--')) { o._.push(a); continue; }
    const [k, ...r] = a.slice(2).split('=');
    if (r.length) o[k] = r.join('='); else if (i + 1 < v.length && !v[i + 1].startsWith('--')) o[k] = v[++i]; else o[k] = true;
  }
  return o;
}
export const lista = (s) => (Array.isArray(s) ? s : String(s ?? '').split(',')).map((x) => String(x).trim()).filter(Boolean);
/** Todos os motivos de um erro de rede, do primeiro ao último: o que o proxy respondeu costuma estar no fim da corrente. */
export function motivos(e) { const l = []; for (let c = e; c && l.length < 6; c = c.cause) if (c.message && !l.includes(c.message)) l.push(c.message); return l.join(' | '); }
export const redeNegou = (m) => /response \(40[37]\)|allowlist|ENOTFOUND|EAI_AGAIN/i.test(m);
/** O fetch do Node só usa o proxy do ambiente quando esta variável existe desde o começo do processo: recomeça com ela. */
export function comProxy(url) {
  if (!(process.env.HTTPS_PROXY || process.env.https_proxy) || process.env.NODE_USE_ENV_PROXY) return;
  const cala = process.allowedNodeEnvironmentFlags.has('--disable-warning') ? ['--disable-warning=UNDICI-EHPA'] : [];
  process.exit(spawnSync(process.execPath, [...cala, fileURLToPath(url), ...process.argv.slice(2)], { stdio: 'inherit', env: { ...process.env, NODE_USE_ENV_PROXY: '1' } }).status ?? 2);
}
/** Este arquivo foi chamado direto? Compara o caminho real: por um atalho de pasta, os dois nomes são diferentes e o programa sairia sem fazer nada. */
export function principal(url) { try { return fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(url)); } catch { return false; } }
