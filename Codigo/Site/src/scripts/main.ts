import { gsap } from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';

gsap.registerPlugin(ScrollTrigger);

const reduzir = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
// ?parado: pula as entradas animadas (para capturas de tela); o resto funciona igual.
const parametros = new URLSearchParams(location.search);
const parado = parametros.has('parado');
// Em ?parado tudo carrega e se assenta na hora, para a captura mostrar o estado real.
if (parado) {
  document.querySelectorAll('img[loading="lazy"]').forEach((img) => img.setAttribute('loading', 'eager'));
  // ?so=<id da seção>: renderiza só essa seção, no topo (capturas de uma parte da página)
  const so = parametros.get('so');
  if (so) {
    document.documentElement.classList.add('so-secao');
    document.getElementById(so)?.classList.add('secao-isolada');
  }
}
const $ = <T extends Element = HTMLElement>(sel: string, root: ParentNode = document) =>
  root.querySelector(sel) as T | null;
const $$ = <T extends Element = HTMLElement>(sel: string, root: ParentNode = document) =>
  Array.from(root.querySelectorAll(sel)) as T[];

/* ------------------------------------------------------------------ */
/* Som: desligado por padrão; usa os sons de interface do próprio jogo */
/* ------------------------------------------------------------------ */
const sons = {
  mover: '/audio/ui-move.mp3',
  confirmar: '/audio/ui-confirm.mp3',
  selecionar: '/audio/ui-select.mp3',
  abrir: '/audio/ui-open.mp3',
} as const;
type Som = keyof typeof sons;
function lerSom() {
  try {
    return localStorage.getItem('fc-som') === '1';
  } catch {
    return false;
  }
}
let somLigado = lerSom();
const cache = new Map<Som, HTMLAudioElement>();
function tocar(nome: Som, volume = 0.35) {
  if (!somLigado) return;
  let a = cache.get(nome);
  if (!a) {
    a = new Audio(sons[nome]);
    cache.set(nome, a);
  }
  const c = a.cloneNode() as HTMLAudioElement;
  c.volume = volume;
  void c.play().catch(() => {});
}
/* Movimento: com movimento reduzido no sistema, tudo que anima sozinho fica parado. */
const pausado = reduzir;
const botaoSom = $('[data-som-botao]');
const estadoSom = $('[data-som-estado]');
function pintarSom() {
  botaoSom?.setAttribute('aria-pressed', String(somLigado));
  if (estadoSom) estadoSom.textContent = somLigado ? 'ligado' : 'desligado';
}
pintarSom();
botaoSom?.addEventListener('click', () => {
  somLigado = !somLigado;
  try {
    localStorage.setItem('fc-som', somLigado ? '1' : '0');
  } catch {
    /* sem armazenamento: o som vale só nesta visita */
  }
  pintarSom();
  tocar('abrir');
});
$$('a, button, [role="tab"]').forEach((el) => {
  el.addEventListener('pointerenter', () => tocar('mover', 0.2));
});
$$('[data-som="confirmar"]').forEach((el) => el.addEventListener('click', () => tocar('confirmar')));

/* ------------------------------------------------------------------ */
/* Easter eggs: J corta, C dá dash, onde o cursor estiver             */
/* ------------------------------------------------------------------ */
const fx = $('[data-fx]');
let px = window.innerWidth / 2;
let py = window.innerHeight / 2;
window.addEventListener('pointermove', (e) => {
  px = e.clientX;
  py = e.clientY;
}, { passive: true });
let alterna = false;
window.addEventListener('keydown', (e) => {
  if (e.repeat || e.ctrlKey || e.metaKey || e.altKey) return;
  const alvo = e.target as HTMLElement;
  if (alvo.closest('input, textarea, select, [contenteditable="true"]')) return;
  const k = e.key.toLowerCase();
  // Atalhos de uma letra desligam junto com o movimento (WCAG 2.1.4)
  if (pausado || !fx || (k !== 'j' && k !== 'c')) return;
  // Com movimento reduzido o golpe não é desenhado; fica só o som (se ligado)
  if (reduzir) {
    tocar(k === 'j' ? 'selecionar' : 'mover', 0.3);
    return;
  }
  const el = document.createElement('span');
  el.className = k === 'j' ? `corte${alterna ? ' diagonal' : ''}` : 'dash';
  alterna = !alterna;
  el.style.left = `${px}px`;
  el.style.top = `${py}px`;
  fx.appendChild(el);
  el.addEventListener('animationend', () => el.remove());
  tocar(k === 'j' ? 'selecionar' : 'mover', 0.3);
});

/* ------------------------------------------------------------------ */
/* Digitação: escreve como o typewriter dos diálogos do jogo           */
/* ------------------------------------------------------------------ */
const digitando = new WeakMap<HTMLElement, number>();
function digitar(el: HTMLElement, texto: string, cps = 60) {
  // Uma nova digitação no mesmo elemento cancela a anterior (troca rápida de ato).
  window.clearTimeout(digitando.get(el));
  digitando.delete(el);
  if (reduzir || parado) {
    el.textContent = texto;
    el.removeAttribute('aria-label');
    return;
  }
  el.setAttribute('aria-label', texto);
  el.textContent = '';
  let i = 0;
  const passo = () => {
    i = Math.min(texto.length, i + 2);
    el.textContent = texto.slice(0, i);
    if (i < texto.length) digitando.set(el, window.setTimeout(passo, 2000 / cps));
    else {
      digitando.delete(el);
      el.removeAttribute('aria-label');
    }
  };
  passo();
}

/* ------------------------------------------------------------------ */
/* Vídeos: só tocam quando estão na tela                              */
/* ------------------------------------------------------------------ */
const videoHero = $<HTMLVideoElement>('[data-hero-video]');
const videoAto = $<HTMLVideoElement>('[data-ato-video]');
const videosNaTela = new Set<HTMLVideoElement>();
// Com JS, quem decide tocar é o observador abaixo (respeitando a pausa); sem JS, o autoplay do HTML vale.
[videoHero, videoAto].forEach((v) => {
  if (!v) return;
  v.removeAttribute('autoplay');
  v.pause();
  if (reduzir) v.controls = true;
});
const ioVideo = new IntersectionObserver((entradas) => {
  entradas.forEach(({ target, isIntersecting }) => {
    const v = target as HTMLVideoElement;
    if (isIntersecting) {
      videosNaTela.add(v);
      if (!pausado) void v.play().catch(() => {});
    } else {
      videosNaTela.delete(v);
      v.pause();
    }
  });
}, { threshold: 0.25 });
[videoHero, videoAto].forEach((v) => v && ioVideo.observe(v));

document.documentElement.classList.toggle('pausado', pausado);

/* ------------------------------------------------------------------ */
/* Terminal do hero: sorteia um if/else novo com as regras do jogo     */
/* (lib/phases/logica/code/code_programs.dart: IfElseProgram.random)   */
/* ------------------------------------------------------------------ */
const ops: [string, (a: number, b: number) => boolean][] = [
  ['>=', (a, b) => a >= b],
  ['>', (a, b) => a > b],
  ['<=', (a, b) => a <= b],
  ['<', (a, b) => a < b],
  ['==', (a, b) => a === b],
  ['!=', (a, b) => a !== b],
];
const variaveis = ['ponte', 'nota', 'vidas', 'idade'];
const sorteia = (n: number) => Math.floor(Math.random() * n);
function valorPara(v: string) {
  if (v === 'nota') return 40 + sorteia(51);
  if (v === 'idade') return 10 + sorteia(21);
  if (v === 'vidas') return sorteia(6);
  return sorteia(5);
}
function novoPrograma() {
  const variavel = variaveis[sorteia(variaveis.length)];
  const [simbolo, aplica] = ops[sorteia(ops.length)];
  const valor = valorPara(variavel);
  const querVerdadeiro = Math.random() < 0.5;
  const candidatos = [-2, -1, 0, 1, 2].map((d) => valor + d).filter((c) => c >= 0 && aplica(valor, c) === querVerdadeiro);
  const constante = candidatos.length ? candidatos[sorteia(candidatos.length)] : valor;
  const ladoIf = Math.random() < 0.5 ? 'DIREITA' : 'ESQUERDA';
  const outro = ladoIf === 'DIREITA' ? 'ESQUERDA' : 'DIREITA';
  const condicao = aplica(valor, constante);
  return {
    memoria: `${variavel} = ${valor}`,
    linhas: [`if (${variavel} ${simbolo} ${constante}) {`, `  esmagar(${ladoIf});`, '} else {', `  esmagar(${outro});`, '}'],
    roda: condicao ? 1 : 3,
  };
}
const terminalHero = $('[data-terminal-sorteado]');
if (terminalHero && !reduzir && !parado) {
  const codigo = $('[data-programa]', terminalHero);
  const mem = $('[data-mem]', terminalHero);
  let visivelHero = true;
  let emFoco = false;
  new IntersectionObserver(([e]) => { visivelHero = e.isIntersecting; }).observe(terminalHero);
  terminalHero.addEventListener('pointerenter', () => { emFoco = true; });
  terminalHero.addEventListener('pointerleave', () => { emFoco = false; });
  window.setInterval(() => {
    if (pausado || !visivelHero || emFoco || document.hidden || !codigo || !mem) return;
    const p = novoPrograma();
    mem.textContent = p.memoria;
    codigo.replaceChildren(...p.linhas.map((l, i) => {
      const span = document.createElement('span');
      span.className = i === p.roda ? 'l roda' : 'l';
      span.textContent = l;
      return span;
    }));
  }, 4500);
}

/* Sprites dos chefes só animam quando o painel da fase aparece (e param depois de alguns ciclos, no CSS) */
const ioFase = new IntersectionObserver((entradas) => {
  entradas.forEach(({ target, isIntersecting }) => {
    if (isIntersecting) target.classList.add('visivel');
  });
}, { threshold: 0.4 });
$$('[data-bioma], [data-herois]').forEach((b) => ioFase.observe(b));

/* ------------------------------------------------------------------ */
/* Abas genéricas (atos da Sentinela, seleção de heróis)               */
/* ------------------------------------------------------------------ */
// O índice `atual` é a única fonte de verdade da aba ativa: o DOM (aria-selected, tabindex,
// painel) é sempre redesenhado a partir dele, nunca lido de volta.
function abas(lista: HTMLElement, aoTrocar: (aba: HTMLElement, indice: number) => void) {
  const tabs = $$<HTMLElement>('[role="tab"]', lista);
  if (!tabs.length) return;
  let atual = Math.max(0, tabs.findIndex((t) => t.getAttribute('aria-selected') === 'true'));
  const pintar = () => {
    tabs.forEach((t, i) => {
      t.setAttribute('aria-selected', String(i === atual));
      t.tabIndex = i === atual ? 0 : -1;
    });
    const aba = tabs[atual];
    document.getElementById(aba.getAttribute('aria-controls') ?? '')?.setAttribute('aria-labelledby', aba.id);
  };
  const ativar = (i: number, foco = false) => {
    const novo = (i + tabs.length) % tabs.length;
    if (foco) tabs[novo].focus();
    if (novo === atual) return;
    atual = novo;
    pintar();
    tocar('selecionar', 0.3);
    aoTrocar(tabs[atual], atual);
  };
  pintar();
  tabs.forEach((t, i) => {
    t.addEventListener('click', () => ativar(i));
    t.addEventListener('keydown', (e) => {
      const passo = ['ArrowRight', 'ArrowDown'].includes(e.key) ? 1 : ['ArrowLeft', 'ArrowUp'].includes(e.key) ? -1 : 0;
      if (passo) ativar(atual + passo, true);
      else if (e.key === 'Home') ativar(0, true);
      else if (e.key === 'End') ativar(tabs.length - 1, true);
      else return;
      e.preventDefault();
    });
  });
}

/* Atos da Sentinela */
const sentinela = $('[data-sentinela]');
if (sentinela) {
  type Ato = { video: string; memoria: string; codigo: string[]; leitura: string };
  const atos: Ato[] = JSON.parse($('[data-atos]', sentinela)?.textContent ?? '[]');
  const terminal = $('[data-terminal] code', sentinela);
  const memoria = $('[data-tela-memoria]', sentinela);
  const leitura = $('[data-tela-leitura]', sentinela);
  const lista = $('[role="tablist"]', sentinela);
  if (lista) abas(lista, (_, i) => {
    const ato = atos[i];
    if (!ato) return;
    if (terminal) digitar(terminal, ato.codigo.join('\n'), 90);
    if (memoria) {
      memoria.textContent = ato.memoria;
      memoria.hidden = !ato.memoria;
    }
    if (leitura) leitura.textContent = ato.leitura;
    if (videoAto && ato.video) {
      videoAto.src = ato.video;
      if (!pausado && videosNaTela.has(videoAto)) void videoAto.play().catch(() => {});
    }
  });
  if (terminal && !reduzir) {
    const texto = terminal.textContent ?? '';
    const inicial = $('[role="tab"][aria-selected="true"]', sentinela);
    ScrollTrigger.create({
      trigger: terminal,
      start: 'top bottom',
      once: true,
      onEnter: () => {
        if (inicial?.getAttribute('aria-selected') === 'true') digitar(terminal, texto, 90);
      },
    });
  }
}

/* Heróis: estudante vira forma de combate, com o clarão do jogo */
const herois = $('[data-herois]');
if (herois) {
  const forma = $<HTMLImageElement>('[data-forma]', herois);
  const clarao = $('[data-clarao]', herois);
  const sprite = $('[data-sprite]', herois);
  const nome = $('[data-nome-palco]', herois);
  const papel = $('[data-papel-palco]', herois);
  const texto = $('[data-texto-palco]', herois);
  abas($('[role="tablist"]', herois)!, (aba) => {
    const id = aba.dataset.heroi!;
    const trocar = () => {
      if (forma) {
        forma.src = `/img/herois/${id}-combate.webp`;
        forma.alt = `${aba.dataset.nome} na forma de combate`;
      }
      if (sprite) {
        sprite.style.setProperty('--folha', `url('/img/herois/${id}-ataque.webp')`);
        // Reinicia os ciclos do golpe para o herói novo
        sprite.style.animation = 'none';
        void sprite.offsetWidth;
        sprite.style.animation = '';
      }
      if (nome) nome.textContent = aba.dataset.nome ?? '';
      if (papel) papel.textContent = aba.dataset.papel ?? '';
      if (texto) texto.textContent = aba.dataset.texto ?? '';
    };
    if (reduzir || !clarao) return trocar();
    gsap.timeline()
      .to(clarao, { opacity: 1, scale: 1.15, duration: 0.14, ease: 'power2.out' })
      .add(trocar)
      .to(clarao, { opacity: 0, scale: 1, duration: 0.45, ease: 'expo.out' });
  });
  // Pré-carrega as outras formas para a troca não piscar vazia.
  ['arthur', 'sofia'].forEach((id) => {
    for (const parte of ['combate', 'ataque']) {
      const i = new Image();
      i.src = `/img/herois/${id}-${parte}.webp`;
    }
  });
}

/* ------------------------------------------------------------------ */
/* Movimento de rolagem                                                */
/* ------------------------------------------------------------------ */
if (!reduzir) {
  // Cartão de título: entra como a vinheta de chefe do jogo
  const marca = $('[data-marca]');
  if (marca && !parado) {
    const letras: HTMLElement[] = [];
    $$('.linha', marca).forEach((linha) => {
      const texto = linha.textContent ?? '';
      linha.textContent = '';
      texto.split('').forEach((l) => {
        const s = document.createElement('span');
        s.textContent = l;
        linha.appendChild(s);
        letras.push(s);
      });
    });
    gsap.timeline({ delay: 0.25 })
      .from('[data-regua]', { scaleX: 0, duration: 0.7, ease: 'expo.out' })
      .from(letras, { opacity: 0, duration: 0.01, stagger: 0.045 }, '<0.1')
      .from('[data-cartao-item]', { opacity: 0, y: 14, duration: 0.6, stagger: 0.08, ease: 'expo.out' }, '-=0.15')
      .from('[data-terminal-sorteado]', { opacity: 0, scale: 0.9, duration: 0.6, ease: 'back.out(1.6)', transformOrigin: '0% 0%' }, '-=0.35');
  }

  // Hero: parallax sutil (o vídeo desce mais devagar que o cartão) só quando o vídeo cobre a tela
  if (!parado) {
    gsap.matchMedia().add('(min-width: 1101px)', () => {
      const rolagemHero = { trigger: '.hero', start: 'top top', end: 'bottom top', scrub: true };
      gsap.to('[data-hero-midia]', { yPercent: 12, ease: 'none', scrollTrigger: rolagemHero });
      gsap.to('[data-cartao]', { y: -80, ease: 'none', scrollTrigger: { ...rolagemHero } });
      gsap.to('[data-terminal-sorteado]', { y: -40, ease: 'none', scrollTrigger: { ...rolagemHero } });
    });
  }

  // Campus: parallax em três planos. O céu fica para trás (desce junto com a rolagem), as torres
  // ficam no meio e o mago com o muro sobe um pouco mais rápido que a página.
  // [de, até] em yPercent; os limites cabem na sangria das camadas (6% acima e abaixo no desktop).
  const cena = $('[data-cena]');
  if (cena) {
    const planos: Record<string, [number, number]> = { ceu: [-5, 5], campus: [-2, 2], frente: [4, -4] };
    // Celular: a janela quadrada não tem sangria; o céu ganha escala para cobrir, o mago mexe menos
    const planosCelular: Record<string, [number, number]> = { ceu: [-3, 3], campus: [-1, 1], frente: [2, -2] };
    gsap.matchMedia().add({ largo: '(min-width: 761px)', estreito: '(max-width: 760px)' }, (ctx) => {
      const largo = Boolean(ctx.conditions?.largo);
      $$('[data-camada]', cena).forEach((img) => {
        const plano = img.dataset.camada ?? '';
        const [de, ate] = (largo ? planos : planosCelular)[plano] ?? [0, 0];
        const escala = !largo && plano === 'ceu' ? 1.08 : 1;
        gsap.fromTo(img, { yPercent: de, scale: escala }, {
          yPercent: ate,
          ease: 'none',
          scrollTrigger: { trigger: cena, start: 'top bottom', end: 'bottom top', scrub: true },
        });
      });
    });
  }

  // Diálogo do Prof. Felipe Belém: o cartão desliza da borda direita com fade e a fala digita junto
  const fala = $('[data-digita]');
  const digitarFala = () => fala && digitar(fala, fala.dataset.digita ?? '', 70);
  const dialogo = $('[data-dialogo]');
  if (dialogo && !parado) {
    gsap.from(dialogo, {
      x: 64,
      opacity: 0,
      duration: 0.8,
      ease: 'expo.out',
      scrollTrigger: { trigger: dialogo, start: 'top 85%', once: true },
      onStart: digitarFala,
    });
  } else if (fala) {
    ScrollTrigger.create({ trigger: fala, start: 'top 85%', once: true, onEnter: digitarFala });
  }

  // Virada para a arena: a torre de luz do templo cresce e ganha força enquanto a travessia sobe
  // por cima do campus, e passa a pulsar quando o templo toma a tela
  const feixe = $('[data-feixe]');
  const raio = feixe && $('[data-raio]', feixe);
  const templo = feixe?.closest('[data-bioma]');
  if (feixe && raio && templo && !parado) {
    gsap.fromTo(raio, { opacity: 0.1, scaleY: 0.35 }, {
      opacity: 1,
      scaleY: 1,
      ease: 'none',
      scrollTrigger: { trigger: templo, start: 'top bottom', end: 'top 25%', scrub: true },
    });
    ScrollTrigger.create({
      trigger: templo,
      start: 'top 25%',
      onEnter: () => feixe.classList.add('aceso'),
      onLeaveBack: () => feixe.classList.remove('aceso'),
    });
  }

  // Títulos: varredura em degraus, como o texto do jogo aparecendo
  if (!parado) $$('.titulo-secao.revela, .chamada.revela').forEach((h) => {
    gsap.from(h, {
      clipPath: 'inset(0 100% 0 0)',
      duration: 0.9,
      ease: 'steps(12)',
      scrollTrigger: { trigger: h, start: 'top 85%', once: true },
    });
  });
  // Cada seção tem a sua entrada (o conteúdo já é visível sem JS; isto só anima a chegada)
  if (!parado) {
    const uma = (trigger: string | Element, start = 'top 86%') => ({ trigger, start, once: true });

    // Chefes: as abas dos atos em cascata, o Terminal com uma escala leve, a tela aproxima ao rolar
    if ($('.atos')) {
      gsap.from('.atos .ato', { y: 16, opacity: 0, duration: 0.5, stagger: 0.09, ease: 'expo.out', scrollTrigger: uma('.atos') });
    }
    const terminalChefe = $('[data-sentinela] .terminal');
    if (terminalChefe) {
      gsap.from(terminalChefe, { scale: 0.92, opacity: 0, duration: 0.7, ease: 'back.out(1.5)', transformOrigin: '50% 0%', scrollTrigger: uma(terminalChefe) });
    }
    if (videoAto) {
      gsap.fromTo(videoAto, { scale: 1.08 }, { scale: 1, ease: 'none', scrollTrigger: { trigger: '[data-sentinela]', start: 'top bottom', end: 'center center', scrub: true } });
    }

    // Heróis: os três nomes em cascata, o retrato cresce de leve
    if ($('[data-herois] .lista')) {
      gsap.from('[data-herois] .opcao', { x: -28, opacity: 0, duration: 0.55, stagger: 0.1, ease: 'expo.out', scrollTrigger: uma('[data-herois] .lista') });
    }
    const retrato = $('[data-retrato]');
    if (retrato) {
      gsap.from(retrato, { scale: 0.9, opacity: 0, duration: 0.8, ease: 'expo.out', transformOrigin: '50% 100%', scrollTrigger: uma(retrato) });
    }

    // Fechamento: o botão salta no lugar
    const acaoFinal = $('#baixar .acao');
    if (acaoFinal) {
      gsap.from(acaoFinal, { scale: 0.85, opacity: 0, duration: 0.6, ease: 'back.out(2)', scrollTrigger: uma(acaoFinal, 'top 92%') });
    }

    // Fases no celular (sem travessia): as fichas dos chefes entram em cascata
    gsap.matchMedia().add('(max-width: 899px)', () => {
      $$('.ficha').forEach((ficha) => {
        gsap.from(ficha.children, { x: 28, opacity: 0, duration: 0.5, stagger: 0.08, ease: 'expo.out', scrollTrigger: uma(ficha) });
      });
    });
  }

}

/* ------------------------------------------------------------------ */
/* Biomas: carrossel horizontal nativo no desktop                      */
/* O trilho é um overflow-x com scroll-snap. Ele só se move com gesto  */
/* horizontal (trackpad, Shift+roda), arraste do mouse, setas ou       */
/* teclado; a roda vertical nunca é interceptada e rola a página.      */
/* ------------------------------------------------------------------ */
gsap.matchMedia().add('(min-width: 900px)', () => {
  const secao = $('.biomas');
  const trilho = $('[data-trilho]');
  const nav = $('[data-navegacao]');
  if (!secao || !trilho || !nav) return;
  const biomas = $$('[data-bioma]', trilho);
  const setas = $$<HTMLButtonElement>('[data-seta]', nav);
  const segmentos = $$('[data-segmento]', nav);
  const camadas = biomas.map((b) => $$('[data-profundidade]', b));
  nav.hidden = false;
  const ac = new AbortController();
  const { signal } = ac;
  const largura = () => trilho.clientWidth || 1;
  const comportamento: ScrollBehavior = reduzir ? 'auto' : 'smooth';

  // Barra de vida do chefe: um segmento por bioma, enchendo em degraus de pixel. O 1º enche enquanto a
  // seção sobe por cima do campus; os outros, conforme o carrossel anda.
  const encher = (i: number, valor: number) => {
    const v = Math.round(gsap.utils.clamp(0, 1, valor) * 10) / 10;
    segmentos[i]?.style.setProperty('--cheio', String(v));
    segmentos[i]?.classList.toggle('cheio', v >= 1);
  };
  const entrada = ScrollTrigger.create({
    trigger: secao,
    start: 'top bottom',
    end: 'top top',
    onUpdate: (st) => encher(0, st.progress),
  });

  let quadro = 0;
  const atualizar = () => {
    quadro = 0;
    const andado = trilho.scrollLeft / largura();
    segmentos.forEach((_, i) => i > 0 && encher(i, andado - (i - 1)));
    setas[0].disabled = andado < 0.02;
    setas[1].disabled = andado > biomas.length - 1.02;
    // Profundidade: cada camada desliza um pouco contra o movimento, mais quanto mais perto
    if (!reduzir) {
      biomas.forEach((_, i) => {
        const desvio = gsap.utils.clamp(-1, 1, i - andado);
        camadas[i].forEach((el) => {
          el.style.transform = `translateX(${desvio * (3 + Number(el.dataset.profundidade) * 3)}%)`;
        });
      });
    }
  };
  const agendar = () => { if (!quadro) quadro = requestAnimationFrame(atualizar); };
  trilho.addEventListener('scroll', agendar, { passive: true, signal });
  window.addEventListener('resize', agendar, { signal });

  const irPara = (i: number) => {
    const alvo = gsap.utils.clamp(0, biomas.length - 1, i);
    trilho.scrollTo({ left: alvo * largura(), behavior: comportamento });
  };
  const atual = () => Math.round(trilho.scrollLeft / largura());
  setas.forEach((s) => s.addEventListener('click', () => {
    irPara(atual() + Number(s.dataset.seta));
    tocar('selecionar', 0.3);
  }, { signal }));

  // Arraste com o mouse (toque e trackpad já arrastam nativamente). Só começa a mover depois de
  // alguns pixels na horizontal, então um clique comum continua sendo clique.
  let inicioX = 0;
  let inicioScroll = 0;
  let segurando = false;
  let arrastou = false;
  const soltar = () => {
    if (!segurando) return;
    segurando = false;
    if (!arrastou) return;
    arrastou = false;
    const fracao = trilho.scrollLeft / largura();
    const destino = Math.abs(fracao - inicioScroll / largura()) > 0.15
      ? (fracao > inicioScroll / largura() ? Math.ceil(fracao) : Math.floor(fracao))
      : Math.round(fracao);
    document.documentElement.classList.remove('arrastando');
    irPara(destino);
  };
  trilho.addEventListener('pointerdown', (e) => {
    if (e.pointerType !== 'mouse' || e.button !== 0) return;
    if ((e.target as HTMLElement).closest('a, button')) return;
    segurando = true;
    inicioX = e.clientX;
    inicioScroll = trilho.scrollLeft;
  }, { signal });
  window.addEventListener('pointermove', (e) => {
    if (!segurando) return;
    const dx = e.clientX - inicioX;
    if (!arrastou && Math.abs(dx) < 6) return;
    if (!arrastou) {
      arrastou = true;
      document.documentElement.classList.add('arrastando');
    }
    trilho.scrollLeft = inicioScroll - dx;
  }, { signal });
  window.addEventListener('pointerup', soltar, { signal });
  window.addEventListener('pointercancel', soltar, { signal });
  trilho.addEventListener('dragstart', (e) => e.preventDefault(), { signal });

  // Fichas dos chefes em cascata quando cada painel aparece (horizontal ou verticalmente)
  let io: IntersectionObserver | undefined;
  if (!reduzir && !parado) {
    const fichas = biomas.map((b) => $$('.ficha > *', b));
    fichas.forEach((f) => gsap.set(f, { x: 40, opacity: 0 }));
    io = new IntersectionObserver((entradas) => {
      entradas.forEach(({ target, isIntersecting }) => {
        if (!isIntersecting) return;
        io?.unobserve(target);
        gsap.to(fichas[biomas.indexOf(target as HTMLElement)], { x: 0, opacity: 1, duration: 0.5, stagger: 0.08, ease: 'expo.out' });
      });
    }, { threshold: 0.45 });
    biomas.forEach((b) => io!.observe(b));
  }

  // ?parado&rolar=biomas-N (N pode ser 1.5): mostra só o carrossel, parado naquela posição, para capturas
  const rolar = parado ? parametros.get('rolar')?.match(/^biomas-([\d.]+)$/) : null;
  if (rolar) {
    document.documentElement.classList.add('so-biomas');
    trilho.style.scrollSnapType = 'none';
    trilho.scrollLeft = (Number(rolar[1]) - 1) * largura();
    encher(0, 1);
  }
  atualizar();

  return () => {
    nav.hidden = true;
    entrada.kill();
    io?.disconnect();
    cancelAnimationFrame(quadro);
    ac.abort();
    document.documentElement.classList.remove('arrastando');
    camadas.flat().forEach((el) => { el.style.transform = ''; });
    trilho.style.scrollSnapType = '';
  };
});

// Movimento reduzido: sem parallax, sem nada preso à rolagem e sem pulso; o cartão do professor
// e a torre de luz só aparecem com um fade simples (o feixe fica aceso e parado)
if (reduzir && !parado) {
  const fade = (el: Element | null, gatilho: Element | null = el, start = 'top 85%') => {
    if (el && gatilho) gsap.from(el, { opacity: 0, duration: 0.6, ease: 'power1.out', scrollTrigger: { trigger: gatilho, start, once: true } });
  };
  fade($('[data-dialogo]'));
  const raio = $('[data-raio]');
  fade(raio, raio?.closest('[data-bioma]') ?? null, 'top 60%');
}

// Toast de conquista ao chegar no fim (com movimento reduzido ele aparece parado)
const toast = $('[data-toast]');
if (toast && !parado) {
  ScrollTrigger.create({
    trigger: '#baixar',
    start: 'top 30%',
    once: true,
    onEnter: () => {
      toast.hidden = false;
      tocar('confirmar', 0.3);
      if (reduzir) {
        window.setTimeout(() => { toast.hidden = true; }, 5000);
        return;
      }
      gsap.fromTo(toast, { y: -24, opacity: 0 }, { y: 0, opacity: 1, duration: 0.5, ease: 'expo.out' });
      gsap.to(toast, { y: -24, opacity: 0, duration: 0.4, delay: 4, ease: 'power2.in', onComplete: () => { toast.hidden = true; } });
    },
  });
}
