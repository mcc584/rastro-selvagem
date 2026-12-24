#!/usr/bin/env node
// Confere um modelo .glb antes de ele entrar no jogo: formato, tamanho em metros, triângulos, texturas e partes de fora do arquivo.
// Uso: glb.mjs arquivo.glb [--max-triangulos 20000] [--max-textura 2048] [--json]
import fs from 'node:fs';
import path from 'node:path';
import { argumentos, principal } from './base.mjs';

const POR_TRIANGULO = { 4: (n) => n / 3, 5: (n) => Math.max(n - 2, 0), 6: (n) => Math.max(n - 2, 0) };
function tamanhoDaImagem(b) {
  if (b.length > 24 && b.readUInt32BE(0) === 0x89504e47) return [b.readUInt32BE(16), b.readUInt32BE(20), 'PNG'];
  if (b.length > 30 && b.toString('latin1', 0, 4) === 'RIFF' && b.toString('latin1', 8, 12) === 'WEBP') return [0, 0, 'WEBP'];
  if (b.length > 4 && b.readUInt16BE(0) === 0xffd8) for (let i = 2; i + 9 < b.length;) { if (b[i] !== 0xff) { i++; continue; } const m = b[i + 1]; if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5), 'JPEG']; i += 2 + b.readUInt16BE(i + 2); }
  return [0, 0, 'desconhecida'];
}
const ident = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
const vezes = (a, b) => { const o = []; for (let c = 0; c < 4; c++) for (let l = 0; l < 4; l++) o.push(a[l] * b[c * 4] + a[4 + l] * b[c * 4 + 1] + a[8 + l] * b[c * 4 + 2] + a[12 + l] * b[c * 4 + 3]); return o; };
function matriz(n) {
  if (n.matrix) return n.matrix; const [x, y, z, w] = n.rotation ?? [0, 0, 0, 1]; const [a, b, c] = n.scale ?? [1, 1, 1]; const t = n.translation ?? [0, 0, 0];
  return [(1 - 2 * (y * y + z * z)) * a, 2 * (x * y + z * w) * a, 2 * (x * z - y * w) * a, 0, 2 * (x * y - z * w) * b, (1 - 2 * (x * x + z * z)) * b, 2 * (y * z + x * w) * b, 0, 2 * (x * z + y * w) * c, 2 * (y * z - x * w) * c, (1 - 2 * (x * x + y * y)) * c, 0, ...t, 1];
}

export function confere(b, { maxTriangulos = 0, maxTextura = 0 } = {}) {
  const erros = []; const avisos = [];
  if (b.length < 20 || b.toString('latin1', 0, 4) !== 'glTF') return { ok: false, erros: ['não é um .glb: os primeiros bytes não são "glTF"'], avisos };
  if (b.readUInt32LE(4) !== 2) erros.push(`versão ${b.readUInt32LE(4)} do formato; o jogo usa a 2`); if (b.readUInt32LE(8) !== b.length) erros.push(`arquivo cortado: diz ter ${b.readUInt32LE(8)} bytes e tem ${b.length}`);
  let j = null; let bin = Buffer.alloc(0);
  for (let i = 12; i + 8 <= b.length;) { const n = b.readUInt32LE(i); const tipo = b.readUInt32LE(i + 4); const c = b.subarray(i + 8, i + 8 + n); if (tipo === 0x4e4f534a) { try { j = JSON.parse(c.toString('utf8')); } catch { erros.push('a descrição do modelo não é um JSON válido'); } } else if (tipo === 0x004e4942) bin = c; i += 8 + n; }
  if (!j) return { ok: false, erros: erros.length ? erros : ['sem a descrição do modelo'], avisos };
  const lista = (k) => j[k] ?? []; for (const [k, l] of [['buffers', lista('buffers')], ['images', lista('images')]]) for (const x of l) if (x.uri && !x.uri.startsWith('data:')) erros.push(`${k}: usa um arquivo de fora (${path.basename(x.uri)})`);
  for (const v of lista('bufferViews')) if ((v.byteOffset ?? 0) + v.byteLength > (lista('buffers')[v.buffer]?.byteLength ?? 0)) { erros.push('dados apontam para fora do arquivo'); break; }
  let tri = 0; let vert = 0; const min = [Infinity, Infinity, Infinity]; const max = [-Infinity, -Infinity, -Infinity]; let semMaterial = 0; let semUv = 0;
  const visita = (i, m, fundo) => {
    const n = lista('nodes')[i]; if (!n || fundo > 64) return; const w = vezes(m, matriz(n)); const malha = n.mesh === undefined ? null : lista('meshes')[n.mesh];
    for (const p of malha?.primitives ?? []) {
      const pos = lista('accessors')[p.attributes?.POSITION]; if (!pos) { erros.push('malha sem posições'); continue; } const qt = p.indices === undefined ? pos.count : lista('accessors')[p.indices]?.count ?? 0; const f = POR_TRIANGULO[p.mode ?? 4]; if (f) tri += f(qt); vert += pos.count;
      if (p.material === undefined) semMaterial++; if (p.attributes.TEXCOORD_0 === undefined) semUv++;
      if (pos.min && pos.max) for (let k = 0; k < 8; k++) { const v = [0, 1, 2].map((e) => (k >> e & 1 ? pos.max : pos.min)[e]); for (let e = 0; e < 3; e++) { const x = w[e] * v[0] + w[4 + e] * v[1] + w[8 + e] * v[2] + w[12 + e]; min[e] = Math.min(min[e], x); max[e] = Math.max(max[e], x); } }
    }
    for (const c of n.children ?? []) visita(c, w, fundo + 1);
  };
  for (const r of lista('scenes')[j.scene ?? 0]?.nodes ?? []) visita(r, ident, 0);
  const texturas = lista('images').map((x) => { const v = lista('bufferViews')[x.bufferView]; if (!v) return { largura: 0, altura: 0, tipo: 'de fora' }; const [largura, altura, tipo] = tamanhoDaImagem(bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength)); return { largura, altura, tipo }; });
  const caixa = Number.isFinite(min[0]) ? { min, max, tamanho: max.map((x, i) => x - min[i]) } : null;
  if (!tri) erros.push('não tem nenhum triângulo'); if (!caixa) erros.push('não dá para saber o tamanho'); else if (caixa.tamanho.some((x) => !Number.isFinite(x)) || Math.max(...caixa.tamanho) <= 0) erros.push('tamanho inválido');
  if (maxTriangulos && tri > maxTriangulos) avisos.push(`${tri} triângulos, acima de ${maxTriangulos}`); if (maxTextura) for (const t of texturas) if (Math.max(t.largura, t.altura) > maxTextura) avisos.push(`textura de ${t.largura}x${t.altura}, acima de ${maxTextura}`);
  if (semMaterial) avisos.push(`${semMaterial} parte(s) sem material`); if (semUv && texturas.length) avisos.push(`${semUv} parte(s) sem coordenada de textura`); if (caixa && Math.max(...caixa.tamanho) > 60) avisos.push(`tem ${Math.max(...caixa.tamanho).toFixed(1)} m: confira a escala`);
  return { ok: !erros.length, erros, avisos, bytes: b.length, triangulos: Math.round(tri), vertices: vert, malhas: lista('meshes').length, materiais: lista('materials').length, texturas, animacoes: lista('animations').map((a) => a.name ?? 'sem nome'), ossos: lista('skins').reduce((s, k) => s + k.joints.length, 0), caixa, exige: j.extensionsRequired ?? [], gerador: j.asset?.generator ?? '' };
}
export const confereArquivo = (f, op) => confere(fs.readFileSync(f), op);
export function resumo(r) {
  if (!r.caixa) return `REPROVADO: ${r.erros.join('; ')}`; const m = r.caixa.tamanho.map((x) => x.toFixed(2)).join(' x ');
  return [`${r.ok ? 'aprovado' : 'REPROVADO'}: ${r.triangulos} triângulos, ${r.materiais} materiais, ${m} m (largura x altura x comprimento), base em y = ${r.caixa.min[1].toFixed(2)}, ${(r.bytes / 1e6).toFixed(1)} MB`, r.texturas.length && `texturas: ${r.texturas.map((t) => `${t.largura}x${t.altura} ${t.tipo}`).join(', ')}`, r.animacoes.length && `animações: ${r.animacoes.join(', ')}`, r.exige.length && `extensões exigidas: ${r.exige.join(', ')}`, ...r.erros.map((e) => `erro: ${e}`), ...r.avisos.map((e) => `aviso: ${e}`)].filter(Boolean).join('\n');
}
if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2)); if (!o._[0]) { console.error('uso: glb.mjs arquivo.glb'); process.exit(2); }
  const r = confereArquivo(o._[0], { maxTriangulos: Number(o['max-triangulos']) || 0, maxTextura: Number(o['max-textura']) || 0 }); console.log(o.json ? JSON.stringify(r) : resumo(r)); process.exit(r.ok ? 0 : 1);
}
