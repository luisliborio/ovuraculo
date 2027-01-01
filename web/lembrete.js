// O que o app precisa do navegador para o lembrete: saber se dá, pedir a
// permissão e se inscrever no serviço de notificações.
(() => {
  const iphone = /iPhone|iPad|iPod/.test(navigator.userAgent)
    || (navigator.userAgent.includes('Macintosh') && navigator.maxTouchPoints > 1);
  const instalado = () => navigator.standalone === true
    || matchMedia('(display-mode: standalone)').matches;
  const daParaUsar = 'serviceWorker' in navigator && 'PushManager' in window
    && 'Notification' in window;

  // O iPhone só mostra o pedido de permissão em resposta a um toque. Por isso o
  // registro já fica pronto antes, e o pedido sai sem esperar nada. Se mesmo
  // assim ele disser que não houve toque, tenta de novo quando o toque termina.
  let registro;
  if (daParaUsar) navigator.serviceWorker.ready.then((r) => { registro = r; });
  const inscrever = async (opcoes) => {
    try {
      return await registro.pushManager.subscribe(opcoes);
    } catch (e) {
      if (Notification.permission !== 'default') throw e;
      await new Promise((ok) => setTimeout(ok, 300));
      return registro.pushManager.subscribe(opcoes);
    }
  };

  window.lembrete = {
    situacao() {
      if (iphone && !instalado()) return 'instalar';
      if (!daParaUsar) return 'sem_suporte';
      return Notification.permission === 'denied' ? 'bloqueado' : 'pronto';
    },
    fuso: () => Intl.DateTimeFormat().resolvedOptions().timeZone,
    lerHora: () => localStorage.getItem('lembrete_hora'),
    guardarHora(h) {
      if (h) localStorage.setItem('lembrete_hora', h);
      else localStorage.removeItem('lembrete_hora');
    },
    async atual() {
      if (!daParaUsar) return null;
      const s = await (await navigator.serviceWorker.ready).pushManager.getSubscription();
      return s && JSON.stringify(s);
    },
    async ligar(chave) {
      registro ??= await navigator.serviceWorker.ready;
      const opcoes = { userVisibleOnly: true, applicationServerKey: chave };
      try {
        return JSON.stringify(await inscrever(opcoes));
      } catch (e) {
        // Já havia uma inscrição feita com outra chave.
        if (e.name !== 'InvalidStateError') throw e;
        await (await registro.pushManager.getSubscription())?.unsubscribe();
        return JSON.stringify(await inscrever(opcoes));
      }
    },
    async desligar() {
      if (!daParaUsar) return;
      const s = await (await navigator.serviceWorker.ready).pushManager.getSubscription();
      if (s) await s.unsubscribe();
    },
  };
})();
