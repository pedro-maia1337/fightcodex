# Site do FightCodex

Landing page de divulgação do FightCodex. Astro + Tailwind + GSAP, saída estática.

## Rodar

```sh
npm install
npm run dev      # http://localhost:4321
npm run build    # gera dist/
```

## Deploy

- **Vercel:** importe o repositório. O preset Astro é detectado sozinho (build `npm run build`, saída `dist`).
- **Cloudflare Pages:** framework preset "Astro", build `npm run build`, pasta de saída `dist`.

Antes de publicar, troque `site` em `astro.config.mjs` pelo domínio real. É ele que monta a URL da imagem de compartilhamento.

## O que ajustar

- **Link da demo:** `src/config.ts` (`DOWNLOAD_URL`). Hoje aponta para a página de releases do repositório do jogo.
- **Plataformas:** `PLATAFORMAS` no mesmo arquivo.
- **Ícones de plataforma e redes:** ainda não existem. Por enquanto os nomes aparecem escritos.

## De onde vem cada imagem

Tudo em `public/img` sai do repositório do jogo e é copiado e otimizado por:

```sh
python3 -I tools/prepare-assets.py <caminho/para/Codigo/Game/assets> <pasta-com-os-snapshots>
```

O script só lê do repositório do jogo, gera a fonte `FightCodexPixel` (TTF e WOFF2), as miniaturas dos professores e os recortes de celular (`-retrato`, `-quadrado`), servidos por `<picture media>` só na faixa que aparece na tela.

Os vídeos em `public/media` e as imagens em `public/img/gameplay` foram renderizados pelo próprio motor do jogo, com a ferramenta de snapshot das fases, rodada numa cópia do repositório. Nenhuma imagem foi gerada por IA.

## Fonte pixel

`FightCodexPixel.ttf` é a Press Start 2P (licença OFL), a fonte do jogo, com as maiúsculas acentuadas consertadas: na original, o Á sai sem acento e o É/Í/Ó usam o desenho da minúscula. Cada acento novo foi composto a partir dos próprios glifos da fonte (`tools/patch-font.py`). A família foi renomeada, como a OFL pede para versões modificadas.

## Easter eggs

- `J` em qualquer lugar da página: golpe de espada no cursor.
- `C`: dash.
- Os dois atalhos desligam junto com o botão "Pausar movimento" (WCAG 2.1.4).
- Botão de som (desligado por padrão): usa os sons de interface do jogo.
- Chegar até o fim da página desbloqueia uma conquista.
- `?parado` na URL desliga as animações de entrada (útil para capturas de tela).
