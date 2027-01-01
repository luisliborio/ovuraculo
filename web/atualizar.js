// Troca sozinho o app por uma versão nova, sem reinstalar.
//
// O app instalado no iPhone volta da memória em vez de recarregar, então quem
// precisa procurar versão nova é a própria página. O GitHub Pages pode entregar
// por até 10 minutos a cópia antiga de um arquivo. Por isso a versão é lida da
// própria página, os programas têm a versão no nome, e só se recarrega depois
// que tudo da versão nova já foi baixado.
(() => {
  const aberta = document.documentElement.dataset.versao;
  const numeros = (v) => v.split('.').map(Number);
  const maior = (a, b) => {
    const [x, y] = [numeros(a), numeros(b)];
    const i = x.findIndex((n, k) => n !== y[k]);
    return i >= 0 && x[i] > y[i];
  };

  let pronta = false; // a versão nova já está guardada no aparelho
  let emCurso = null;

  const baixar = async () => {
    navigator.serviceWorker?.getRegistration().then((r) => r?.update()).catch(() => {});
    const r = await fetch(document.baseURI, { cache: 'no-store' });
    if (!r.ok) throw new Error(r.status);
    const nova = (await r.text()).match(/data-versao="([\d.]+)"/)?.[1];
    if (!nova || !maior(nova, aberta)) return 'atual';
    const programas = ['flutter_bootstrap', 'main.dart', 'atualizar', 'lembrete'];
    await Promise.all(programas.map(async (p) => {
      const a = await fetch(`${p}.${nova}.js`);
      if (!a.ok) throw new Error(a.status);
      await a.arrayBuffer();
    }));
    pronta = true;
    return 'nova';
  };
  const procurar = () => emCurso ??= baixar().finally(() => { emCurso = null; });

  const digitando = () => {
    let e = document.activeElement;
    while (e?.shadowRoot?.activeElement) e = e.shadowRoot.activeElement;
    return ['INPUT', 'TEXTAREA'].includes(e?.tagName);
  };
  // Se depois de recarregar a página ainda veio antiga, espera antes de tentar
  // de novo, para nunca ficar recarregando sem parar.
  const recarregar = () => {
    if (Date.now() - Number(sessionStorage.recarregou_em ?? 0) < 60000) return;
    sessionStorage.recarregou_em = Date.now();
    location.reload();
  };

  const ESPERAS = [5000, 30000];
  const aoVoltar = async (tentativa = 0) => {
    if (document.hidden) return;
    if (pronta) return recarregar();
    try {
      if (await procurar() === 'nova' && !digitando()) recarregar();
    } catch {
      // Ao acordar, o iPhone pode levar alguns segundos para ter internet.
      if (tentativa < ESPERAS.length) setTimeout(aoVoltar, ESPERAS[tentativa], tentativa + 1);
    }
  };

  window.atualizacao = {
    async procurar() {
      try {
        return pronta ? 'nova' : await procurar();
      } catch {
        return 'falhou';
      }
    },
    aplicar: () => location.reload(),
  };

  if (!aberta) return; // rodando no computador de quem programa
  addEventListener('load', () => aoVoltar());
  addEventListener('online', () => aoVoltar());
  addEventListener('pageshow', (e) => { if (e.persisted) aoVoltar(); });
  document.addEventListener('visibilitychange', () => aoVoltar());
  // Com o app aberto por muito tempo: baixa agora e troca na próxima volta.
  setInterval(() => { if (!document.hidden && !pronta) procurar().catch(() => {}); }, 300000);
})();
