#!/usr/bin/env node
// Pontos de restauração, versão estável e publicação. Tudo no histórico do Git; nada é apagado nem sobrescrito sem --confirma.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { RAIZ, ESTADO, agora, legivel, roda, git, temGit, temChave, leLinhas, acrescenta, argumentos, principal } from './base.mjs';
import { portaoValido } from './resultados.mjs';

export class Recusa extends Error {}
const nega = (m) => { throw new Recusa(m); };
/** Máquina sem nome configurado no Git também precisa conseguir guardar um ponto. */
const assina = () => (git('config', 'user.email').saida ? [] : ['-c', 'user.name=Equipe', '-c', 'user.email=equipe@localhost']);
const pede = (r, oque) => (r.ok ? r.saida : nega(`${oque}: ${r.erro.split('\n').slice(0, 3).join(' ')}`));

/** Árvore com tudo o que está na pasta agora, inclusive o que ainda não foi para o histórico. Usa um índice à parte: não mexe no de quem trabalha. */
export function arvoreAtual() {
  if (!temGit()) return ''; const idx = path.join(os.tmpdir(), `indice_equipe_${process.pid}`); const real = path.resolve(RAIZ, git('rev-parse', '--git-path', 'index').saida);
  try { if (fs.existsSync(real)) fs.copyFileSync(real, idx); const env = { ...process.env, GIT_INDEX_FILE: idx }; pede(roda('git', ['add', '-A'], { env }), 'não consegui ler a pasta'); return pede(roda('git', ['write-tree'], { env }), 'não consegui guardar a pasta'); } finally { fs.rmSync(idx, { force: true }); fs.rmSync(`${idx}.lock`, { force: true }); }
}
export function pontos() {
  if (!temGit()) return []; const r = git('for-each-ref', '--format=%(refname)%09%(objectname)%09%(tree)%09%(committerdate:iso-strict)%09%(subject)', 'refs/pontos');
  return r.saida.split('\n').filter(Boolean).map((l) => { const [ref, commit, arvore, quando, motivo] = l.split('\t'); return { n: ref.split('/').pop(), commit, arvore, quando: new Date(quando).toISOString().replace(/\.\d+Z/, 'Z'), motivo }; }).sort((a, b) => a.n.localeCompare(b.n));
}
export const ultimoPonto = () => pontos().at(-1) ?? null;

const EMAIL = /[\w.+-]{2,}@(?:[\w-]+\.)+(?:com|net|org|edu|gov|br|pt|io|dev|app|me|info|co|gg|tv|us|uk|eu|de|fr|es)\b/i;      // só finais conhecidos: em Python, a@b.max é conta com matriz
function temEmail(l) { for (let k = l.indexOf('@'); k >= 0; k = l.indexOf('@', k + 1)) { const m = l.slice(Math.max(0, k - 64), k + 80).match(EMAIL); if (m && !/noreply|no-reply|exempl|example/i.test(m[0])) return true; } return false; }
/** Texto que não pode ir para um repositório público: chave de acesso, e-mail de pessoa, caminho de usuário desta máquina. */
export function vazamentos(arqs) {
  const e = []; const casa = os.homedir();
  for (const f of arqs) {
    const p = path.join(RAIZ, f); if (!fs.existsSync(p) || !fs.statSync(p).isFile() || fs.statSync(p).size > 3e6 || !/\.(gd|gdshader|gdshaderinc|md|txt|json|jsonl|cfg|godot|sh|py|mjs|html|yml|yaml|tscn|tres)$/.test(f)) continue;
    fs.readFileSync(p, 'utf8').split('\n').forEach((l, i) => {
      if (temChave(l)) e.push(`${f}:${i + 1}: chave de acesso`);
      if (temEmail(l) && !/^build\/LICENCAS|\/LICEN/i.test(f)) e.push(`${f}:${i + 1}: e-mail`);
      if (casa.length > 5 && casa !== '/root' && l.includes(casa) || /C:\\+Users\\+(?!root|Public|<)[\w.-]+|\/(?:home|Users)\/(?!runner\b)[\w.-]+\/\w/.test(l)) e.push(`${f}:${i + 1}: caminho de uma pessoa`);
    });
  }
  return e;
}
const mudadosDesde = (ref) => pede(git('diff', '--name-only', ref), 'diferença').split('\n').filter(Boolean);

export function ponto(motivo = 'sem motivo', { envia = false } = {}) {
  if (!temGit()) nega('esta pasta não é um repositório Git');
  const arvore = arvoreAtual(); const u = ultimoPonto(); let p = u;
  if (u?.arvore !== arvore) {
    const cab = git('rev-parse', '--verify', 'HEAD'); const n = String(Number(u?.n ?? 0) + 1).padStart(4, '0'); const c = pede(git(...assina(), 'commit-tree', arvore, ...(cab.ok ? ['-p', cab.saida] : []), '-m', motivo), 'não consegui criar o ponto'); pede(git('update-ref', `refs/pontos/${n}`, c), 'não consegui guardar o ponto'); p = ultimoPonto();
  }
  let marca = '';
  if (envia) {
    const v = vazamentos(git('diff', '--name-only', 'origin/main', p.commit).saida.split('\n').filter(Boolean)); if (v.length) nega(`não enviei, porque o repositório é público:\n${v.join('\n')}`);
    marca = `ponto-${p.quando.slice(0, 16).replace(/[-:]/g, '').replace('T', '-')}`; if (!git('rev-parse', '--verify', `refs/tags/${marca}`).ok) pede(git('tag', marca, p.commit), 'marca'); let r = roda('git', ['push', 'origin', `refs/tags/${marca}`], { timeout: 120000 }); if (!r.ok) r = roda('git', ['push', 'origin', `${p.commit}:refs/heads/pontos/${marca}`], { timeout: 120000 }); if (!r.ok) nega(`o ponto ${p.n} está guardado nesta máquina, mas o envio falhou: ${r.erro.split('\n').slice(-3).join(' ')}`);
  }
  return { ...p, novo: u?.arvore !== arvore, marca };
}

/** Mostra o que mudaria; com confirma, guarda o estado de agora e volta. O que não existia no ponto sai do caminho sem ser apagado. */
export function volta(alvo, { confirma = false } = {}) {
  const p = pontos().find((x) => x.n === String(alvo).padStart(4, '0')); const ref = p?.commit ?? (commitDe(alvo) || nega(`não existe o ponto ou versão "${alvo}"`));
  const agoraA = arvoreAtual(); const l = pede(git('diff-tree', '-r', '--name-status', '--no-renames', agoraA, `${ref}^{tree}`), 'comparação').split('\n').filter(Boolean).map((x) => x.split('\t'));
  if (!confirma || !l.length) return { mudancas: l, feito: false };
  const g = ponto(`antes de voltar para ${alvo}`); const sai = l.filter((x) => x[0] === 'D').map((x) => x[1]); const vem = l.filter((x) => x[0] !== 'D').map((x) => x[1]); const s = path.join(ESTADO, `sobras_${g.n}`);
  for (const f of sai) { fs.mkdirSync(path.dirname(path.join(s, f)), { recursive: true }); fs.renameSync(path.join(RAIZ, f), path.join(s, f)); }
  if (vem.length) { const t = path.join(os.tmpdir(), `volta_${process.pid}.txt`); fs.writeFileSync(t, vem.join('\0')); try { pede(git('restore', `--source=${ref}`, '--worktree', `--pathspec-from-file=${t}`, '--pathspec-file-nul'), 'volta'); } finally { fs.rmSync(t, { force: true }); } }
  return { mudancas: l, feito: true, guardado: g.n, sobras: sai.length ? path.relative(RAIZ, s) : '' };
}

/** Versões publicadas. O arquivo vai no repositório e vale para todas as sessões; a marca do Git é um extra, porque nem todo acesso deixa enviar marca. */
export const VERSOES = path.join(RAIZ, 'equipe', 'versoes.jsonl');
export const publicadas = () => leLinhas(VERSOES);
const commitDe = (alvo) => { for (const x of [alvo, publicadas().find((v) => `v${v.versao}` === alvo)?.commit]) { const r = x && git('rev-parse', '--verify', '--quiet', `${x}^{commit}`); if (r?.ok) return r.saida; } return ''; };
const porVersao = (a, b) => { const [x, y] = [a, b].map((v) => v.replace(/^v/, '').split('.').map(Number)); return y[0] - x[0] || y[1] - x[1] || y[2] - x[2]; };
export function numeros() {
  const t = (f) => { try { return fs.readFileSync(path.join(RAIZ, f), 'utf8'); } catch { return ''; } }; const jogo = t('project.godot').match(/^config\/version="([^"]+)"/m)?.[1] ?? ''; const exe = [...new Set([...t('export_presets.cfg').matchAll(/(?:file|product)_version="([^"]*)"/g)].map((m) => m[1]))];
  return { jogo, exe, combinam: Boolean(jogo) && exe.length > 0 && exe.every((v) => v === `${jogo}.0` || v === jogo), marcas: [...new Set([...(temGit() ? git('tag', '--list', 'v*').saida.split('\n') : []), ...publicadas().map((v) => `v${v.versao}`)])].filter((v) => /^v\d+\.\d+\.\d+$/.test(v)).sort(porVersao) };
}
export function situacao() {
  const n = numeros(); const v = portaoValido(); const est = git('rev-parse', '--verify', '--short', 'refs/heads/estavel').saida || git('rev-parse', '--verify', '--short', 'refs/remotes/origin/estavel').saida; const base = est && git('rev-list', '--count', `${est}..HEAD`).saida;
  return { ramo: git('branch', '--show-current').saida, versao: n.jogo, numerosCombinam: n.combinam, marcas: n.marcas, estavel: est || null, commitsDepoisDaEstavel: est ? Number(base) : null, semGuardar: git('status', '--porcelain').saida.split('\n').filter(Boolean).length, semEnviar: Number(git('rev-list', '--count', 'origin/main..HEAD').saida || 0), portao: v.ok ? `aprovado em ${legivel(v.quando)}` : v.porque };
}

/** O que impede publicar. Vazio quer dizer que pode. */
export function impedimentos(versao) {
  const e = []; const n = numeros(); const s = situacao(); const v = portaoValido();
  if (!/^\d+\.\d+\.\d+$/.test(versao || '')) e.push('a versão tem três números, como 1.2.0'); if (n.jogo !== versao) e.push(`project.godot diz ${n.jogo || 'nada'}`); if (!n.combinam) e.push(`export_presets.cfg diz ${n.exe.join(', ') || 'nada'}`);
  if (n.marcas.includes(`v${versao}`)) e.push(`v${versao} já foi publicada`); if (s.ramo !== 'main') e.push(`o ramo é ${s.ramo || 'nenhum'}, e não main`); if (s.semGuardar) e.push(`${s.semGuardar} arquivo(s) mudados fora do histórico`); if (!v.ok) e.push(`portão: ${v.porque}`);
  if (s.estavel && !git('merge-base', '--is-ancestor', s.estavel, 'HEAD').ok) e.push('a versão estável não faz parte de main'); const vaz = vazamentos(mudadosDesde(commitDe(n.marcas[0] ?? '') || pede(git('hash-object', '-t', 'tree', '/dev/null'), 'árvore vazia'))); if (vaz.length) e.push(`dados que não podem ser públicos: ${vaz.slice(0, 5).join('; ')}`);
  return e;
}
export function publica(versao, notas = '', { envia = true } = {}) {
  const e = impedimentos(versao); if (e.length) nega(`não dá para publicar ${versao}:\n- ${e.join('\n- ')}`);
  const creditos = git('log', '-1', '--format=%(trailers)').saida.trim(); acrescenta(VERSOES, { versao, commit: pede(git('rev-parse', 'HEAD'), 'HEAD'), quando: agora(), notas });
  pede(git('add', '--', path.relative(RAIZ, VERSOES)), 'registro da versão'); pede(git(...assina(), 'commit', '-q', '-m', `Versão ${versao} publicada${creditos ? `\n\n${creditos}` : ''}`), 'registro da versão');
  pede(git(...assina(), 'tag', '-a', `v${versao}`, '-m', `Versão ${versao}${notas ? `\n\n${notas}` : ''}`), 'marca'); pede(git('update-ref', 'refs/heads/estavel', pede(git('rev-parse', 'HEAD'), 'HEAD')), 'versão estável'); let aviso = '';
  if (envia) {
    const r = roda('git', ['push', 'origin', 'main', 'estavel'], { timeout: 180000 }); if (!r.ok) nega(`registrada nesta máquina, mas o envio falhou: ${r.erro.split('\n').slice(-3).join(' ')}`);
    if (!roda('git', ['push', 'origin', `refs/tags/v${versao}`], { timeout: 60000 }).ok) aviso = `a marca v${versao} ficou só nesta máquina, porque este acesso não envia marcas; no GitHub, a versão está no ramo estavel e em equipe/versoes.jsonl`;
  }
  return { ...situacao(), ...(aviso ? { aviso } : {}) };
}

const AJUDA = `Versões e pontos de restauração
  ponto "motivo" [--envia]        guarda a pasta inteira como está, sem mexer em nada; --envia manda também para o GitHub
  lista                           pontos desta máquina e versões publicadas
  volta <ponto|v1.0.0> [--confirma]   mostra o que mudaria; com --confirma, guarda o estado de agora e volta
  situacao                        ramo, versão, estável, portão
  confere 1.2.0                   diz o que falta para publicar
  publica 1.2.0 [--notas "..."]   marca a versão, avança o ramo estavel e envia
  vazamentos                      procura chave, e-mail e caminho de pessoa no que ainda não foi enviado`;
export function comando(v) {
  const o = argumentos(v); const [c, a] = o._;
  switch (c) {
    case 'ponto': { const p = ponto(a, { envia: Boolean(o.envia) }); return `${p.novo ? 'ponto' : 'nada mudou desde o ponto'} ${p.n}: ${p.motivo}${p.marca ? ` (enviado como ${p.marca})` : ''}`; }
    case 'lista': return [...pontos().map((p) => `${p.n}  ${legivel(p.quando)}  ${p.motivo}`), ...numeros().marcas.map((m) => `${m}  versão publicada`)].join('\n') || 'nenhum ponto ainda';
    case 'volta': { const r = volta(a, { confirma: Boolean(o.confirma) }); const l = r.mudancas.slice(0, 30).map(([s, f]) => `  ${{ D: 'sai do caminho', A: 'volta a existir', M: 'volta como era' }[s] ?? s}: ${f}`).join('\n'); if (!r.mudancas.length) return 'já está igual'; return `${r.feito ? `voltei para ${a}; o estado de antes é o ponto ${r.guardado}${r.sobras ? `, e o que sobrou está em ${r.sobras}` : ''}` : `voltar para ${a} mudaria ${r.mudancas.length} arquivo(s); repita com --confirma para fazer`}\n${l}`; }
    case 'situacao': return o.json ? JSON.stringify(situacao()) : Object.entries(situacao()).map(([k, x]) => `${k}: ${Array.isArray(x) ? x.join(', ') || 'nenhuma' : x ?? 'nenhuma'}`).join('\n');
    case 'confere': { const e = impedimentos(a); if (e.length) nega(`falta para publicar ${a}:\n- ${e.join('\n- ')}`); return `pronto para publicar ${a}`; }
    case 'publica': return Object.entries(publica(a, o.notas === true ? '' : o.notas)).map(([k, x]) => `${k}: ${Array.isArray(x) ? x.join(', ') : x}`).join('\n');
    case 'vazamentos': { const f = [...new Set([...mudadosDesde('origin/main'), ...git('ls-files', '--others', '--exclude-standard').saida.split('\n').filter(Boolean)])]; const e = vazamentos(f); if (e.length) nega(e.join('\n')); return `${f.length} arquivo(s) conferidos, nada que não possa ser público`; }
    default: return AJUDA;
  }
}
if (principal(import.meta.url)) {
  try { console.log(comando(process.argv.slice(2))); } catch (e) { console.error(e instanceof Recusa ? `recusado: ${e.message}` : e.stack); process.exit(e instanceof Recusa ? 1 : 2); }
}
