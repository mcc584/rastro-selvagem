#!/usr/bin/env node
// Modelos 3D pelo Meshy: prepara o pedido, envia, acompanha, recebe, confere e deixa pronto para entrar no jogo.
// Endereços, campos e preços vêm do cliente oficial (@meshy-ai/meshy-mcp-server 0.7.0, lido em 24/12/2026). Sem acesso configurado, diz isso e para.
import fs from 'node:fs';
import path from 'node:path';
import { RAIZ, EQUIPE, agora, legivel, gravaJson, leJson, comTrava, argumentos, motivos, redeNegou, comProxy, principal } from './base.mjs';
import { confere, resumo } from './glb.mjs';
import { nova } from './fila.mjs';

export class Recusa extends Error {}
const nega = (m) => { throw new Recusa(m); };
const HOST = process.env.MESHY_API_HOST || 'https://api.meshy.ai';
const PEDIDOS = path.join(EQUIPE, 'modelos');
/** Quando a conexão do claude.ai respondeu pela última vez. Um script não a enxerga: quem conduz a conversa chama get_balance e anota. Só a data, sem plano nem saldo, porque o repositório é público. */
const CONEXAO = path.join(PEDIDOS, 'conexao.json');
/** Preço em créditos do Meshy por modelo de geração: malha e textura (2K ou 4K). */
export const PRECOS = { 'meshy-t2.5': [5, 10], 'meshy-7.1': [20, 10], 'meshy-6': [20, 10], 'meshy-6-lite': [5, 10] };
/** Limites do jogo por tipo de coisa: triângulos do modelo inteiro e lado da textura. */
export const TIPOS = {
  objeto: { triangulos: 5000, textura: 1024, pasta: 'assets/props', agente: 'mundo', dica: 'single object, standing on flat ground' },
  construcao: { triangulos: 20000, textura: 2048, pasta: 'assets/props', agente: 'mundo', dica: 'single building, open doorway, standing on flat ground' },
  veiculo: { triangulos: 30000, textura: 2048, pasta: 'assets/props', agente: 'mundo', dica: 'single vehicle, wheels as separate parts, no driver, no brand or logo' },
  arma: { triangulos: 15000, textura: 2048, pasta: 'assets/weapons', agente: 'programador', dica: 'single hunting firearm, side view proportions, no brand or logo' },
  animal: { triangulos: 16000, textura: 2048, pasta: 'assets/animals', agente: 'animacao', dica: 'single wild animal, neutral standing pose, four legs apart, mouth closed' },
  planta: { triangulos: 4000, textura: 1024, pasta: 'assets/props', agente: 'mundo', dica: 'single plant, no pot, no ground' },
};

// ------------------------------------------------------------------ conversa com o Meshy
async function chama(metodo, rota, corpo, espera = metodo === 'POST' ? 60000 : 30000) {
  const h = { accept: 'application/json', 'user-agent': 'node' }; if (corpo) h['content-type'] = 'application/json'; if (process.env.MESHY_API_KEY) h.authorization = `Bearer ${process.env.MESHY_API_KEY}`;
  let r; try { r = await fetch(HOST + rota, { method: metodo, headers: h, body: corpo && JSON.stringify(corpo), signal: AbortSignal.timeout(espera) }); } catch (e) {
    const m = motivos(e); throw Object.assign(new Recusa(redeNegou(m) ? `a rede desta máquina não deixa chegar em ${new URL(HOST).host}` : `sem resposta do Meshy: ${m}. Um pedido de criação que não respondeu não é repetido sozinho, para não cobrar duas vezes`), { motivo: 'rede' });
  }
  const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch { /* resposta que não é do Meshy */ }
  if (r.ok && j) return j; const m = j?.message ?? j?.error ?? t.slice(0, 160);
  if (/allowlist|agent-proxy|blocked/i.test(t) && !j) throw Object.assign(new Recusa(`a rede desta máquina não deixa chegar em ${new URL(HOST).host}`), { motivo: 'rede' });
  const oque = { 401: 'o Meshy não aceitou a chave, ou não há chave', 402: 'créditos insuficientes no Meshy', 403: 'a conta do Meshy não permite isso', 404: 'o Meshy não achou essa tarefa', 429: 'limite de pedidos do Meshy; tente em alguns segundos' }[r.status] ?? `o Meshy respondeu ${r.status}`;
  throw Object.assign(new Recusa(`${oque}${m ? `: ${m}` : ''}`), { motivo: r.status === 401 ? 'chave' : 'meshy', status: r.status });
}
/** O que existe de verdade agora. Nada aqui é suposto: ou respondeu, ou não. */
export async function estado() {
  const s = { host: new URL(HOST).host, chave: process.env.MESHY_API_KEY ? 'na variável MESHY_API_KEY' : 'não há nesta máquina', conexao: leJson(CONEXAO)?.confirmada ?? null, acesso: false, creditos: null, porque: '' };
  try { const b = await chama('GET', '/openapi/v1/balance'); s.acesso = true; s.creditos = b.balance; if (!process.env.MESHY_API_KEY) s.chave = 'guardada nas configurações do ambiente'; } catch (e) { if (!(e instanceof Recusa)) throw e; s.porque = e.message; } return s;
}
export function confirma() { const c = { confirmada: agora() }; fs.mkdirSync(PEDIDOS, { recursive: true }); gravaJson(CONEXAO, c); return c; }

// ------------------------------------------------------------------ pedidos
const arq = (id) => path.join(PEDIDOS, `${id}.json`);
export const pedidos = () => (fs.existsSync(PEDIDOS) ? fs.readdirSync(PEDIDOS).filter((f) => /^M-\d+\.json$/.test(f)).sort().map((f) => leJson(path.join(PEDIDOS, f))).filter(Boolean) : []);
export const le = (id) => leJson(arq(id)) ?? nega(`não existe o pedido ${id}`);
const guarda = (p, oque) => { if (oque) p.historico.push({ quando: agora(), oque }); p.atualizado = agora(); gravaJson(arq(p.id), p); return p; };

/** Monta o pedido completo: o texto em inglês que o Meshy entende melhor, os limites do jogo e o preço. Não envia nada. */
export function prepara({ pedido, descricao, tipo = 'objeto', nome = '', triangulos = 0, altura = 0, modelo = 'meshy-t2.5' }) {
  const T = TIPOS[tipo] ?? nega(`tipo desconhecido: ${tipo}. Existem: ${Object.keys(TIPOS).join(', ')}`); if (!PRECOS[modelo]) nega(`modelo desconhecido: ${modelo}. Existem: ${Object.keys(PRECOS).join(', ')}`);
  if (!pedido) nega('diga o que o dono pediu'); if (!descricao) nega('falta --descricao com o texto em inglês para o Meshy: o que é, material, cor, estado de uso'); const n = String(nome).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '') || nega('dê um --nome curto para o arquivo');
  const prompt = `${String(descricao).trim().replace(/\.$/, '')}. ${T.dica}. Realistic, game asset.`; if (prompt.length > 800) nega(`o texto tem ${prompt.length} letras; o Meshy aceita 800`); const tri = Number(triangulos) || T.triangulos; const lim = modelo === 'meshy-t2.5' ? 30000 : 300000; if (tri < 100 || tri > lim) nega(`${tri} triângulos: ${modelo} aceita de 100 a ${lim}`);
  const [malha, textura] = PRECOS[modelo]; const previa = { mode: 'preview', prompt, ai_model: modelo, target_polycount: tri, target_formats: ['glb'], auto_size: true, origin_at: 'bottom', ...(modelo === 'meshy-t2.5' ? { model_type: 'smart-topology' } : { topology: 'triangle', should_remesh: true }) };
  return comTrava('modelos', () => {
    if (pedidos().some((p) => p.nome === n && !['NO JOGO', 'FALHOU'].includes(p.status))) nega(`já existe um pedido em andamento com o nome ${n}`); const id = `M-${String(Math.max(0, ...pedidos().map((p) => Number(p.id.slice(2)))) + 1).padStart(4, '0')}`;
    return guarda({ id, nome: n, tipo, pedido, prompt, triangulos: tri, altura: Number(altura) || null, creditos: { malha, textura }, corpo: previa, status: 'PREPARADO', criado: agora(), atualizado: agora(), meshy: { previa: null, textura: null }, arquivo: '', conferencia: null, historico: [] }, 'pedido preparado; nada foi enviado');
  });
}
export async function envia(id, { confirma = false, sohMalha = false } = {}) {
  const p = le(id); const fase = p.status === 'PREPARADO' ? 'previa' : p.status === 'MALHA PRONTA' && !sohMalha ? 'textura' : nega(`${id} está ${p.status}; não há o que enviar`); const custo = p.creditos[fase === 'previa' ? 'malha' : 'textura'];
  if (!confirma) nega(`isto gasta ${custo} créditos do Meshy. Mostre o pedido ao dono e, se ele concordar, repita com --confirma`);
  const r = await chama('POST', '/openapi/v2/text-to-3d', fase === 'previa' ? p.corpo : { mode: 'refine', preview_task_id: p.meshy.previa, enable_pbr: true, texture_resolution: '2k', target_formats: ['glb'] }); if (!r.result) nega('o Meshy respondeu sem o número da tarefa');
  p.meshy[fase] = r.result; p.status = fase === 'previa' ? 'FAZENDO A MALHA' : 'FAZENDO A TEXTURA'; return guarda(p, `enviado ao Meshy (${fase}, ${custo} créditos)`);
}
/** Consulta até terminar ou até o tempo dado. Quando a textura fica pronta, baixa e confere. */
export async function acompanha(id, segundos = 0) {
  const fim = Date.now() + segundos * 1000;
  for (let pausa = 5000; ; pausa = Math.min(pausa * 1.5, 30000)) {
    const p = le(id); const fase = p.status === 'FAZENDO A MALHA' ? 'previa' : p.status === 'FAZENDO A TEXTURA' ? 'textura' : null; if (!fase) return p;
    const t = await chama('GET', `/openapi/v2/text-to-3d/${encodeURIComponent(p.meshy[fase])}`); p.andamento = t.progress ?? 0;
    if (t.status === 'SUCCEEDED') { p.vence = t.expires_at ? new Date(t.expires_at).toISOString() : null; if (fase === 'previa') { p.status = 'MALHA PRONTA'; p.miniatura = t.thumbnail_url ?? ''; return guarda(p, 'malha pronta; falta a textura'); } p.status = 'PRONTO'; guarda(p, 'textura pronta'); return recebe(id, t.model_urls?.glb ?? nega('o Meshy não liberou o arquivo .glb nesta conta')); }
    if (['FAILED', 'CANCELED'].includes(t.status)) { p.status = 'FALHOU'; return guarda(p, `o Meshy não conseguiu: ${t.task_error?.message || t.status}`); }
    guarda(p); if (Date.now() + pausa > fim) return p; await new Promise((r) => setTimeout(r, pausa));
  }
}
/** Recebe o .glb de um endereço do Meshy ou de um arquivo (quando a geração foi feita pela conexão do claude.ai) e confere. */
export async function recebe(id, origem) {
  const p = le(id); if (p.status === 'NO JOGO') nega(`${id} já está no jogo`); let b;
  if (/^https:\/\//.test(origem) || (process.env.MESHY_API_HOST && origem.startsWith(HOST))) { const r = await fetch(origem, { signal: AbortSignal.timeout(180000) }); if (!r.ok) nega(`o arquivo não baixou: resposta ${r.status}`); b = Buffer.from(await r.arrayBuffer()); } else { if (!fs.existsSync(origem)) nega(`não achei ${origem}`); b = fs.readFileSync(origem); }
  if (b.length > 120e6) nega(`arquivo de ${(b.length / 1e6).toFixed(0)} MB: grande demais`); const T = TIPOS[p.tipo]; const c = confere(b, { maxTriangulos: Math.round(p.triangulos * 1.25), maxTextura: Math.max(T.textura, 2048) });
  const alvo = path.join(PEDIDOS, `${p.nome}.glb`); fs.mkdirSync(PEDIDOS, { recursive: true }); fs.writeFileSync(`${alvo}.novo`, b); fs.renameSync(`${alvo}.novo`, alvo); p.arquivo = path.relative(RAIZ, alvo).replace(/\\/g, '/'); p.conferencia = c; p.status = c.ok ? 'CONFERIDO' : 'REPROVADO';
  return guarda(p, c.ok ? `recebido e conferido: ${resumo(c).split('\n')[0]}` : `reprovado: ${c.erros.join('; ')}`);
}
/** Coloca o modelo aprovado na pasta certa, anota a origem e abre a tarefa de quem vai usá-lo no jogo. */
export function integra(id) {
  const p = le(id); if (p.status !== 'CONFERIDO') nega(`${id} está ${p.status}; só entra no jogo o que foi conferido`); const T = TIPOS[p.tipo]; const alvo = `${T.pasta}/${p.nome}.glb`; if (fs.existsSync(path.join(RAIZ, alvo))) nega(`${alvo} já existe; dê outro nome ou peça autorização para trocar`);
  fs.mkdirSync(path.join(RAIZ, T.pasta), { recursive: true }); fs.copyFileSync(path.join(RAIZ, p.arquivo), path.join(RAIZ, alvo)); const lic = path.join(RAIZ, 'build', 'LICENCAS.txt'); fs.mkdirSync(path.dirname(lic), { recursive: true }); fs.appendFileSync(lic, `${fs.existsSync(lic) ? '\n' : ''}${alvo}\n  Gerado no Meshy (meshy.ai) a pedido do dono do jogo, em ${agora().slice(0, 10)}. Pedido ${p.id}. Confira no plano da conta se o uso comercial está liberado.\n`);
  const t = nova({ titulo: `Usar no jogo o modelo ${p.nome} feito no Meshy`, chave: `modelo:${p.id}`, prioridade: 'ALTA', agente: T.agente, origem: 'meshy', descricao: `Pedido do dono: ${p.pedido}\nArquivo: ${alvo}\n${resumo(p.conferencia)}${p.altura ? `\nAltura desejada: ${p.altura} m` : ''}\nImportar, acertar a escala, dar colisão, ligar ao jogo, tirar foto e rodar o portão.` }).tarefa;
  p.status = 'NO JOGO'; p.destino = alvo; p.tarefa = t.id; return guarda(p, `copiado para ${alvo}; ${t.id} liga o modelo ao jogo`);
}

const linha = (p) => `${p.id} ${p.status}${p.andamento && p.status.startsWith('FAZENDO') ? ` ${p.andamento}%` : ''}: ${p.nome} (${p.tipo}, até ${p.triangulos} triângulos)`;
const AJUDA = `Modelos 3D pelo Meshy
  estado                          diz se há acesso e quantos créditos restam
  confirmar                       anota que a conexão do claude.ai respondeu agora (depois de um get_balance que deu certo)
  preparar "o que o dono pediu" --descricao "texto em inglês" --nome arquivo --tipo ${Object.keys(TIPOS).join('|')} [--triangulos n] [--altura m]
  enviar M-0001 --confirma        gasta créditos: primeiro a malha, depois a textura
  acompanhar M-0001 [--espera 600]
  receber M-0001 arquivo.glb      quando a geração foi feita pela conexão do claude.ai
  integrar M-0001                 põe na pasta do jogo e abre a tarefa
  lista      ver M-0001`;
export async function comando(v) {
  const o = argumentos(v); const [c, a, b] = o._;
  switch (c) {
    case 'estado': { const s = await estado(); return o.json ? JSON.stringify(s) : [`Pela conexão do claude.ai: ${s.conexao ? `respondeu em ${legivel(s.conexao)}` : 'nunca confirmada'}. Este programa não a enxerga: ela está ligada se houver ferramentas do Meshy, como get_balance, na lista de quem conduz a conversa.`, `Pela chave da API: ${s.acesso ? `${s.creditos} créditos` : `sem acesso, ${s.porque}`}. Chave ${s.chave}.`].join('\n'); }
    case 'confirmar': return `anotado: a conexão do claude.ai respondeu em ${legivel(confirma().confirmada)}`;
    case 'preparar': { const p = prepara({ pedido: a, descricao: o.descricao === true ? '' : o.descricao, tipo: o.tipo, nome: o.nome === true ? '' : o.nome, triangulos: o.triangulos, altura: o.altura, modelo: o.modelo }); return `${linha(p)}\ntexto: ${p.prompt}\ncusto: ${p.creditos.malha} créditos da malha e ${p.creditos.textura} da textura. Nada foi enviado.`; }
    case 'enviar': return linha(await envia(a, { confirma: Boolean(o.confirma) }));
    case 'acompanhar': { const p = await acompanha(a, Number(o.espera) || 0); return `${linha(p)}\n${p.historico.at(-1).oque}`; }
    case 'receber': { const p = await recebe(a, b ?? nega('diga o arquivo')); return `${linha(p)}\n${resumo(p.conferencia)}`; }
    case 'integrar': { const p = integra(a); return `${linha(p)}\n${p.historico.at(-1).oque}`; }
    case 'lista': return pedidos().map(linha).join('\n') || 'nenhum pedido de modelo';
    case 'ver': return JSON.stringify(le(a), null, 2);
    default: return AJUDA;
  }
}
if (principal(import.meta.url)) {
  comProxy(import.meta.url);
  comando(process.argv.slice(2)).then((s) => console.log(s), (e) => { console.error(e.constructor.name === 'Recusa' ? `recusado: ${e.message}` : e.stack); process.exitCode = e.constructor.name === 'Recusa' ? 1 : 2; });
}
