// Envia o lembrete diário do Ovuráculo por notificação (Web Push).
//
// No painel do Supabase: Edge Functions, nome "lembrete", com a verificação de
// JWT desligada. Quem pode mandar enviar é conferido aqui, pelo segredo que
// fica no banco. Não há nenhuma chave para copiar: a função cria as dela.

const SITE = "https://luisliborio.github.io/ovuraculo/";

const LEMBRETE = { title: "Ovuráculo", body: "Como foi hoje? Toque para registrar." };
const TESTE = { title: "Ovuráculo", body: "Teste: o lembrete está funcionando." };

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

type Lembrete = { id: string; endpoint: string; p256dh: string; auth: string; teste: boolean };
type Config = { segredo: string; url: string | null; publica: string; privada: JsonWebKey };

const URL_BANCO = Deno.env.get("SUPABASE_URL")!;

function chaveDoServidor(): string {
  const novas = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  return novas["default"] ?? Object.values(novas)[0] ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
}

/** Chama a API do banco com a permissão do servidor. */
async function banco(metodo: string, caminho: string, corpo?: unknown) {
  const chave = chaveDoServidor();
  const headers: Record<string, string> = {
    apikey: chave,
    "Content-Type": "application/json",
    Prefer: "return=representation",
  };
  // Só a chave antiga é um JWT; a nova vai apenas em "apikey".
  if (chave.startsWith("ey")) headers.Authorization = `Bearer ${chave}`;
  const r = await fetch(`${URL_BANCO}/rest/v1/${caminho}`, {
    method: metodo,
    headers,
    body: corpo === undefined ? undefined : JSON.stringify(corpo),
  });
  if (!r.ok) throw new Error(`banco ${r.status}: ${await r.text()}`);
  return await r.json();
}

/** Lê as chaves de envio; na primeira vez, cria. */
async function config(): Promise<Config> {
  const [c] = await banco("GET", "lembrete_config?select=*");
  if (!c) throw new Error("lembrete_config vazia");
  if (!c.publica) {
    const par = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, [
      "sign",
      "verify",
    ]) as CryptoKeyPair;
    const publica = b64(await crypto.subtle.exportKey("raw", par.publicKey));
    const privada = await crypto.subtle.exportKey("jwk", par.privateKey);
    // "publica is null": se duas chamadas chegarem juntas, só a primeira grava.
    await banco("PATCH", "lembrete_config?publica=is.null", { publica, privada });
    return config();
  }
  if (c.url !== URL_BANCO) await banco("PATCH", "lembrete_config?unico=is.true", { url: URL_BANCO });
  return c;
}

const txt = (s: string) => new TextEncoder().encode(s);

function b64(b: ArrayBuffer | Uint8Array): string {
  return btoa(String.fromCharCode(...new Uint8Array(b)))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function deB64(s: string): Uint8Array<ArrayBuffer> {
  return Uint8Array.from(atob(s.replaceAll("-", "+").replaceAll("_", "/")), (c) => c.charCodeAt(0));
}

function juntar(...partes: Uint8Array[]): Uint8Array<ArrayBuffer> {
  const r = new Uint8Array(partes.reduce((n, p) => n + p.length, 0));
  let i = 0;
  for (const p of partes) {
    r.set(p, i);
    i += p.length;
  }
  return r;
}

/** Assinatura que identifica este servidor ao serviço de notificações (RFC 8292). */
async function autorizacao(endpoint: string, c: Config): Promise<string> {
  const chave = await crypto.subtle.importKey(
    "jwk",
    c.privada,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const corpo = [
    { typ: "JWT", alg: "ES256" },
    { aud: new URL(endpoint).origin, exp: Math.floor(Date.now() / 1000) + 12 * 3600, sub: SITE },
  ].map((o) => b64(txt(JSON.stringify(o)))).join(".");
  const assinatura = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, chave, txt(corpo));
  return `vapid t=${corpo}.${b64(assinatura)}, k=${c.publica}`;
}

async function derivar(ikm: Uint8Array<ArrayBuffer>, salt: Uint8Array<ArrayBuffer>, info: Uint8Array<ArrayBuffer>, n: number) {
  const k = await crypto.subtle.importKey("raw", ikm, "HKDF", false, ["deriveBits"]);
  return new Uint8Array(
    await crypto.subtle.deriveBits({ name: "HKDF", hash: "SHA-256", salt, info }, k, n * 8),
  );
}

/** Cifra a mensagem para que só o aparelho consiga ler (RFC 8291). */
async function cifrar(texto: string, l: Lembrete): Promise<Uint8Array<ArrayBuffer>> {
  const curva = { name: "ECDH", namedCurve: "P-256" };
  const aparelho = deB64(l.p256dh);
  const par = await crypto.subtle.generateKey(curva, true, ["deriveBits"]) as CryptoKeyPair;
  const minha = new Uint8Array(await crypto.subtle.exportKey("raw", par.publicKey));
  const dele = await crypto.subtle.importKey("raw", aparelho, curva, false, []);
  const comum = new Uint8Array(
    await crypto.subtle.deriveBits({ name: "ECDH", public: dele }, par.privateKey, 256),
  );
  const ikm = await derivar(comum, deB64(l.auth), juntar(txt("WebPush: info\0"), aparelho, minha), 32);
  const salt = crypto.getRandomValues(new Uint8Array(16));
  const cek = await derivar(ikm, salt, txt("Content-Encoding: aes128gcm\0"), 16);
  const iv = await derivar(ikm, salt, txt("Content-Encoding: nonce\0"), 12);
  const k = await crypto.subtle.importKey("raw", cek, "AES-GCM", false, ["encrypt"]);
  const cifrado = await crypto.subtle.encrypt({ name: "AES-GCM", iv }, k, juntar(txt(texto), new Uint8Array([2])));
  // salt, tamanho do bloco (4096), tamanho da chave e chave
  return juntar(salt, new Uint8Array([0, 0, 16, 0, minha.length]), minha, new Uint8Array(cifrado));
}

async function enviar(l: Lembrete, c: Config): Promise<void> {
  const nota = l.teste ? TESTE : LEMBRETE;
  // Este formato também é entendido direto pelo iPhone (iOS 18.4 ou mais novo),
  // mesmo que o programa do site não consiga rodar na hora.
  const texto = JSON.stringify({
    web_push: 8030,
    notification: { ...nota, navigate: SITE, lang: "pt-BR", tag: "lembrete" },
  });
  let erro: string | null = null;
  let status = 0;
  try {
    const r = await fetch(l.endpoint, {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(10000),
      headers: {
        Authorization: await autorizacao(l.endpoint, c),
        "Content-Encoding": "aes128gcm",
        "Content-Type": "application/octet-stream",
        TTL: "10800",
        Urgency: "high",
        Topic: "lembrete",
      },
      body: await cifrar(texto, l),
    });
    status = r.status;
    if (!r.ok) erro = `${status} ${(await r.text()).slice(0, 200)}`;
  } catch (e) {
    erro = String(e).slice(0, 200);
  }
  const filtro = `lembretes?id=eq.${l.id}`;
  // O aparelho cancelou a inscrição: o app cria outra quando for aberto.
  if (status === 404 || status === 410) {
    await banco("DELETE", filtro);
    return;
  }
  await banco("PATCH", filtro, {
    erro,
    ...(erro === null ? { enviado_em: new Date().toISOString() } : {}),
    // Falha passageira: tenta de novo no próximo minuto.
    ...(erro !== null && !l.teste && (status === 0 || status === 429 || status >= 500)
      ? { ultimo_dia: null }
      : {}),
  });
}

function responder(status: number, corpo: unknown): Response {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const { acao } = await req.json().catch(() => ({}));
    if (acao !== "chave" && acao !== "enviar") return responder(400, { erro: "ação desconhecida" });
    const c = await config();
    // A chave pública é mesmo pública: o navegador precisa dela para se inscrever.
    if (acao === "chave") return responder(200, { chave: c.publica });
    if (req.headers.get("x-segredo") !== c.segredo) return responder(401, { erro: "não autorizado" });
    const vez: Lembrete[] = await banco("POST", "rpc/lembretes_da_vez", {});
    await Promise.all(vez.map((l) => enviar(l, c)));
    return responder(200, { enviados: vez.length });
  } catch (e) {
    console.error(e);
    return responder(500, { erro: "falha no servidor; veja os registros da função" });
  }
});
