#!/usr/bin/env node
// Painel web da equipe. Só atende esta máquina (127.0.0.1) e só lê; os dados vêm de estado.mjs a cada pedido.
// Uso: painel.mjs [--porta 4180]      painel.mjs --exporta arquivo.html   (um retrato em um arquivo só, para mandar a alguém)
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { RELATORIOS, argumentos, grava, principal } from './base.mjs';
import { coleta } from './estado.mjs';

const HTML = path.join(path.dirname(fileURLToPath(import.meta.url)), 'painel.html');
const CSP = "default-src 'none'; connect-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";
export const retrato = (d = coleta()) => fs.readFileSync(HTML, 'utf8').replace('/*RETRATO*/null', () => JSON.stringify(d).replace(/</g, '\\u003c').replace(/\u2028|\u2029/g, ' '));

export function servidor() {
  return http.createServer((q, r) => {
    const manda = (cod, tipo, corpo) => { r.writeHead(cod, { 'content-type': `${tipo}; charset=utf-8`, 'content-security-policy': CSP, 'x-content-type-options': 'nosniff', 'referrer-policy': 'no-referrer', 'cache-control': 'no-store' }); r.end(q.method === 'HEAD' ? undefined : corpo); };
    // página de outro site aberta no mesmo navegador não consegue ler o painel
    if (!/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(q.headers.host ?? '')) return manda(403, 'text/plain', 'só nesta máquina'); if (!['GET', 'HEAD'].includes(q.method)) return manda(405, 'text/plain', 'só leitura');
    const u = new URL(q.url, 'http://127.0.0.1').pathname;
    try {
      if (u === '/') return manda(200, 'text/html', fs.readFileSync(HTML, 'utf8')); if (u === '/api/estado') return manda(200, 'application/json', JSON.stringify(coleta()));
      const m = u.match(/^\/relatorio\/([\w-]+\.md)$/); if (m && fs.existsSync(path.join(RELATORIOS, m[1]))) return manda(200, 'text/plain', fs.readFileSync(path.join(RELATORIOS, m[1]), 'utf8'));
    } catch (e) { return manda(500, 'text/plain', `não consegui ler os dados: ${e.message}`); }
    return manda(404, 'text/plain', 'não existe');
  });
}
if (principal(import.meta.url)) {
  const o = argumentos(process.argv.slice(2));
  if (o.exporta) { const f = path.resolve(o.exporta === true ? 'painel.html' : o.exporta); grava(f, retrato()); console.log(`painel gravado em ${f}`); } else {
    const porta = Number(o.porta) || 4180; const s = servidor(); s.on('error', (e) => { console.error(e.code === 'EADDRINUSE' ? `a porta ${porta} está ocupada; use --porta outra` : e.message); process.exit(1); }); s.listen(porta, '127.0.0.1', () => console.log(`Painel em http://127.0.0.1:${porta} (Ctrl+C para fechar)`));
  }
}
