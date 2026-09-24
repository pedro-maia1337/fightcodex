# Tarefa: implementar a tela "Sobre" do FightCodex

## Contexto

FightCodex: Codex das Estruturas é um jogo mobile 2D de ação/plataforma em **Flutter + Flame** (alvo Android/iOS, também rodado no Windows durante o desenvolvimento). O objetivo pedagógico é ensinar estruturas de dados e algoritmos para estudantes de Ciência da Computação (Estrutura de Dados I e II). Cada estrutura vira um bioma/fase com um boss que encarna suas propriedades; a estrutura geral é um hub central ("O Repositório") com fases-boss independentes.

O menu principal já existe e usa uma cena em camadas com parallax:
`camada-1-fundo`, `camada-2-campus`, `camada-3-frente`, `camada-4-interface` e os textos `texto-titulo-fightcodex`, `texto-jogar`, `texto-como-jogar`, `texto-sair`.

Você vai criar uma nova tela, **"Sobre"**, acessada por um novo item no menu, com uma breve descrição do projeto e a lista de integrantes, seguindo a mesma linguagem visual e a mesma arquitetura em camadas.

## ⚠️ Fluxo de trabalho: branch obrigatória

**Toda esta tarefa deve ser feita numa branch nova, criada antes de qualquer alteração. Não faça commits na `main` (nem na `develop`, se existir).**

1. Rode `git status`. Se houver alterações não commitadas que não são suas, **pare e avise** em vez de misturá-las nesta feature.
2. Atualize a branch base (`develop` se existir, senão `main`): `git checkout <base> && git pull`.
3. Crie a branch da feature: `git checkout -b feat/tela-sobre`. Se o repositório já usar outro padrão de nome (ex.: `feature/...`, prefixo com número de issue), siga o padrão existente.
4. Faça commits pequenos e com mensagens descritivas, na convenção que o projeto já usa (ex.: Conventional Commits). Uma sugestão de sequência:
   - `chore(assets): declara assets/sobre no pubspec` (os arquivos já estão no repositório; se eles ainda aparecerem como não versionados no `git status`, inclua-os neste commit)
   - `refactor(menu): extrai parallax para componente reutilizável` (se necessário)
   - `feat(sobre): cria tela sobre com camadas e painel`
   - `feat(menu): adiciona item SOBRE ao menu principal`
5. Ao final, **não faça merge**. Deixe a branch pronta para Pull Request, com o nome da branch e o resumo de entrega (seção "Entrega") prontos para servir de descrição do PR.

## Antes de escrever código

1. Explore o projeto e entenda **como o menu principal foi implementado**: se é um `FlameGame`/`World`/`Component`, um widget Flutter com `GameWidget`, overlays, ou uma mistura. Identifique como o parallax é feito (ParallaxComponent, deslocamento por ponteiro, giroscópio, animação automática), como a navegação entre telas acontece (router do Flame, `Navigator`, overlays, estado) e como os assets estão organizados e declarados no `pubspec.yaml`.
2. **Siga os padrões existentes.** Não introduza um novo sistema de rotas, gerenciador de estado ou pacote se o projeto já tiver um equivalente. Se precisar de uma dependência nova, justifique no resumo final.
3. Se encontrar algo ambíguo que mude a arquitetura, prefira a solução mais próxima do que o menu já faz e registre a decisão no resumo.

## Assets

### Estrutura oficial (já existe no repositório; NÃO reorganize)

Os assets desta feature **já foram adicionados** ao projeto com a estrutura abaixo, na **raiz `assets/`** (não existe `assets/images/`). Essa é a estrutura oficial. Não mova, não renomeie e não crie pastas novas.

```
assets/
├── menu/                                  ← menu principal (existente)
│   ├── camada-1-fundo.png                 1672×941
│   ├── camada-2-campus.png                1672×941, transparente
│   ├── camada-3-frente.png                1672×941, transparente
│   ├── camada-4-interface.png             1672×941, transparente (referência de layout)
│   ├── texto-titulo-fightcodex.png        554×73
│   ├── texto-jogar.png                    223×48 (estado selecionado, com seta)
│   ├── texto-como-jogar.png               288×45
│   ├── texto-sair.png                     114×45
│   ├── menu-completo.png                  referência visual, NÃO vai para o build
│   └── preview-parallax.png               referência visual, NÃO vai para o build
├── sobre/                                 ← tudo o que foi gerado para a feature Sobre
│   ├── texto-titulo-sobre.png             320×64
│   ├── texto-subtitulo-codex.png          470×28
│   ├── texto-sobre.png                    168×45 (item do menu, normal)
│   ├── texto-sobre-selecionado.png        198×45 (item do menu, com seta)
│   ├── texto-voltar.png                   208×45
│   ├── texto-voltar-selecionado.png       224×45
│   ├── ui-painel-9slice.png               192×192
│   ├── ui-painel-ornamento.png            32×32
│   ├── ui-divisor.png                     512×30
│   ├── ui-moldura-avatar.png              96×96
│   ├── ui-moldura-avatar-selecionada.png  96×96
│   ├── ui-seta-cima.png                   24×24
│   ├── ui-seta-baixo.png                  24×24
│   └── avatares/
│       ├── avatar-massara.png             84×84
│       ├── avatar-pedro.png               84×84
│       ├── avatar-thiago.png              84×84
│       ├── avatar-ferreira.png            84×84
│       └── avatar-beloni.png              84×84
└── mockups/                               ← SÓ referência visual, NUNCA vai para o build
    ├── mock-menu-com-sobre.png            como o menu deve ficar com o item SOBRE
    └── mock-tela-sobre.png                como a tela Sobre deve ficar
```

### Regras

- **`assets/mockups/` é o gabarito visual da tarefa.** Abra as duas imagens antes de implementar e compare o resultado com elas no fim. Essa pasta **não pode** ser declarada no `pubspec.yaml`.
- **Declaração no `pubspec.yaml`:** no Flutter, declarar uma pasta **não inclui as subpastas**. Declare explicitamente:
  ```yaml
  flutter:
    assets:
      - assets/sobre/
      - assets/sobre/avatares/
  ```
  - Para `assets/menu/`, **mantenha a declaração que já existe** no projeto.
  - Se `assets/menu/` for declarado como pasta inteira, os dois arquivos de referência (`menu-completo.png` e `preview-parallax.png`) entram no build. Nesse caso, troque a declaração por uma lista arquivo a arquivo, sem esses dois, e registre isso no resumo.
  - **Nunca** declare `assets/mockups/`.
- **Onde cada tela busca seus arquivos:** o código do menu carrega `texto-sobre.png` e `texto-sobre-selecionado.png` de **`assets/sobre/`**, porque foram gerados nesta feature, mesmo aparecendo no menu.
- **Caminhos centralizados:** crie uma classe ou arquivo de constantes para `assets/menu/` e outro para `assets/sobre/`, sem strings de caminho espalhadas pelo código. Se o projeto já tiver um arquivo de constantes de assets, estenda o existente.
- **Código:** crie a tela num módulo próprio da feature (ex.: `lib/features/sobre/` ou o equivalente na organização atual). Componentes reutilizáveis de **código** (painel 9-slice, botão com estado selecionado, parallax extraído) podem ir para uma pasta compartilhada de widgets/componentes. Os PNGs continuam onde estão.

### Como usar cada asset

| Arquivo (em `assets/sobre/`) | Uso | Observações |
|---|---|---|
| `texto-titulo-sobre.png` | título do painel | centralizado no topo |
| `texto-subtitulo-codex.png` | subtítulo | logo abaixo do título |
| `ui-painel-9slice.png` | painel de conteúdo | cantos de 32 px, bordas uniformes; desenhar em **escala 2 com filtro nearest** (cantos de 64 px na tela) |
| `ui-painel-ornamento.png` | losango decorativo | sobreposto no centro da borda superior e, espelhado verticalmente, no centro da inferior, na mesma escala 2 do painel |
| `ui-divisor.png` | separador entre descrição e integrantes | tamanho nativo, não esticar |
| `ui-moldura-avatar.png` / `...-selecionada.png` | moldura dos cards | 96×96; o avatar vai no miolo, com deslocamento de 6 px |
| `avatares/avatar-<id>.png` | retrato do integrante | 84×84, fundo azul-marinho já aplicado; `<id>` = campo `id` do arquivo de dados |
| `texto-voltar.png` / `...-selecionado.png` | botão voltar | mesmo comportamento dos itens do menu |
| `ui-seta-cima.png` / `ui-seta-baixo.png` | indicadores de rolagem | só aparecem quando há conteúdo naquela direção |
| `texto-sobre.png` / `...-selecionado.png` | novo item do **menu principal** | altura 45 (35 de letra), igual aos itens atuais |

### Assets que ainda NÃO existem (usar fallback)

Os arquivos abaixo foram planejados, mas **ainda não estão no repositório**. A tela precisa funcionar sem eles, e o código já deve procurá-los em `assets/sobre/`, para que funcionem automaticamente quando forem adicionados:

| Arquivo esperado | Fallback enquanto não existir |
|---|---|
| `camada-1-fundo-sobre.png` | usar `assets/menu/camada-1-fundo.png` com uma camada escura semitransparente por cima (~40% de azul-marinho #0E1A33), simulando a noite |
| `camada-2-campus-sobre.png` | usar `assets/menu/camada-2-campus.png`, com o mesmo escurecimento |
| `camada-3-frente-sobre.png` | usar `assets/menu/camada-3-frente.png` |
| `fx-estrela.png` | desenhar as estrelas proceduralmente (pixel de 2×2 px piscando em branco-azulado), ou omitir |
| `fx-glifos-estruturas.png` | omitir o efeito de glifos |
| `logo-puc-minas-mono.png` | omitir o logo do rodapé |

Detecte a ausência sem lançar exceção (ex.: tentar carregar e cair no fallback, ou checar o `AssetManifest`). Liste no resumo final quais fallbacks ficaram ativos. **Não declare no `pubspec.yaml` arquivos que não existem**, porque o build quebra. A declaração por pasta (`assets/sobre/`) já cobre os arquivos novos quando eles chegarem.

## Requisitos funcionais

### Menu principal
- Adicionar o item **SOBRE** entre **COMO JOGAR** e **SAIR**, reposicionando os itens para manter o espaçamento vertical uniforme que já existe.
- Ele deve se comportar exatamente como os outros itens: estado normal/selecionado (seta `>` e ciano), navegação por teclado/controle se o menu já suportar, e toque/clique.
- Selecionar SOBRE abre a tela Sobre.

### Tela Sobre – composição (de trás para frente)
1. **Camada 1**: fundo noturno (ou o fallback escurecido do menu; veja "Assets que ainda NÃO existem"). Estrelas animadas com `fx-estrela.png` espalhadas em posições pseudoaleatórias **com seed fixa** na metade superior, cada uma com fase de animação diferente, cerca de 20 a 30 estrelas.
2. **Camada 2**: campus.
3. **Camada 3**: frente com o personagem lendo (enquanto não existir, use a camada 3 do menu). Os glifos de `fx-glifos-estruturas.png` surgem perto do livro (por volta de x≈540, y≈430 na resolução-base; ajuste olhando a arte), sobem lentamente com leve oscilação lateral, pulsam com os 4 frames e somem com fade-out. Um glifo novo a cada ~1,2 s, no máximo 6 simultâneos, reciclando componentes (sem alocar indefinidamente).
4. **Camada 4 (UI)**: painel à direita, título, subtítulo, descrição, divisor, grade de integrantes e botão voltar.

### Parallax
- Reutilize **o mesmo mecanismo de parallax do menu**, com a mesma intensidade relativa por camada (fundo move menos, frente move mais). A UI não sofre parallax.
- Se o menu tiver a lógica de parallax acoplada, extraia para um componente/mixin reutilizável e use nas duas telas, sem alterar o comportamento visual do menu.

### Painel e conteúdo
- Painel com `ui-painel-9slice.png` via 9-slice (no Flame, `NineTileBox`/`NineTileBoxComponent`; em Flutter, `centerSlice`), ocupando aproximadamente a área x 960–1620, y 110–880 da resolução-base, proporcional em outras telas.
- Dentro do painel, em ordem: título, subtítulo, descrição em parágrafo, divisor, grade de integrantes (2 colunas; cada card com moldura + avatar, nome e papel/função abaixo), logo institucional opcional no rodapé.
- **Textos da descrição, nomes e papéis são renderizados como texto**, não imagem, usando uma fonte pixel **empacotada no projeto** (funciona offline). Se o menu já usa uma fonte, use a mesma; se não, use `Silkscreen` ou `Press Start 2P` (licença OFL) adicionadas em `assets/fonts` e declaradas no `pubspec.yaml`. Cor do texto principal branca-azulada (#E6EEF8), destaques em ciano (#35E0F0).
- Se o conteúdo não couber, a área interna do painel rola verticalmente (arrasto no mobile, roda do mouse e setas no Windows), mostrando `ui-seta-cima`/`ui-seta-baixo` somente quando houver conteúdo naquela direção. O título pode ficar fixo e o restante rolar.
- Tocar/focar um card de integrante troca a moldura para a versão selecionada. Nenhuma outra ação é necessária agora.

### Dados
Centralize o conteúdo num único arquivo de dados (por exemplo `lib/.../sobre_data.dart`, seguindo a organização de pastas do projeto), para que editar texto ou integrantes não exija mexer em layout:

```dart
class Integrante {
  final String id;      // usado para achar avatar-<id>.png
  final String nome;
  final String papel;   // ex.: "Programação", "Arte", "Game Design"
  const Integrante({required this.id, required this.nome, required this.papel});
}

const String descricaoProjeto =
  'FightCodex: Codex das Estruturas é um jogo de ação e plataforma criado para '
  'ensinar estruturas de dados e algoritmos. Cada estrutura é um bioma, e cada '
  'boss encarna suas propriedades, vantagens e armadilhas: vencer exige entender '
  'inserção, remoção, balanceamento e complexidade, e não só reflexo.';

const List<Integrante> integrantes = [
  Integrante(id: 'massara',  nome: 'Massara',  papel: 'Papel'),
  Integrante(id: 'pedro',    nome: 'Pedro',    papel: 'Papel'),
  Integrante(id: 'thiago',   nome: 'Thiago',   papel: 'Papel'),
  Integrante(id: 'ferreira', nome: 'Ferreira', papel: 'Papel'),
  Integrante(id: 'beloni',   nome: 'Beloni',   papel: 'Papel'),
];
```

Os `id`s correspondem aos arquivos já existentes em `sobre/avatares/` (`avatar-massara.png`, `avatar-pedro.png`, `avatar-thiago.png`, `avatar-ferreira.png`, `avatar-beloni.png`). Nomes completos e papéis serão preenchidos depois; mantenha os valores acima como placeholder.

São **5 integrantes**. Na grade de 2 colunas, o quinto card fica sozinho na última linha e deve ser **centralizado horizontalmente**.

### Navegação de volta
- Botão **VOLTAR** no canto inferior do painel (normal/selecionado como os itens do menu).
- Também voltar com: gesto/botão voltar do Android (`PopScope` ou equivalente do projeto), `Esc` e `Backspace` no Windows.
- Ao voltar, o menu principal deve reaparecer com o item **SOBRE** selecionado.

### Transições
- Entrada e saída com fade de ~300 ms (ou a transição que o projeto já usa entre telas, se houver).
- Na entrada, o painel pode surgir com fade + leve deslizamento da direita (~250 ms). Nada mais elaborado que isso.

## Requisitos não funcionais

- **Pixel art nítida**: filtro de amostragem *nearest* (`FilterQuality.none` / `Paint()..filterQuality = FilterQuality.none`) em todos os sprites, sem suavização.
- **Escala e proporção**: respeite a mesma estratégia do menu (viewport fixa com letterbox, `FixedResolutionViewport`, `BoxFit.cover` etc.). A tela deve ficar correta em 16:9, 19.5:9 (celulares modernos), 4:3 (tablets) e em janela redimensionável no Windows. Em telas mais largas que a arte, o fundo cobre; a UI respeita `SafeArea`/notch.
- **Desempenho**: 60 fps em dispositivo intermediário; carregar as imagens da tela Sobre ao entrar e liberar o cache delas ao sair (a menos que o projeto já faça preload global).
- **Acessibilidade básica**: área de toque mínima de 48×48 dp no VOLTAR e nos cards; texto da descrição com tamanho legível (mínimo equivalente a 14 sp em celular).
- Sem strings de conteúdo espalhadas pelo layout: tudo vem do arquivo de dados.

## Critérios de aceite

- [ ] Item SOBRE aparece no menu com estados normal/selecionado e abre a nova tela.
- [ ] A tela Sobre mostra as 4 camadas na ordem correta, com parallax equivalente ao do menu.
- [ ] Estrelas piscam e glifos sobem do livro em loop sem vazamento de componentes.
- [ ] Painel 9-slice escala sem distorcer cantos em todas as proporções testadas.
- [ ] Descrição e integrantes vêm do arquivo de dados; rolagem funciona quando o conteúdo excede o painel.
- [ ] VOLTAR, botão/gesto voltar do Android e Esc retornam ao menu com SOBRE selecionado.
- [ ] Sem crash com assets faltando (placeholders exibidos e listados).
- [ ] Menu principal continua visualmente idêntico ao anterior, exceto pelo novo item.
- [ ] `flutter analyze` sem novos avisos; build roda no Windows e Android.
- [ ] Todo o trabalho está na branch `feat/tela-sobre` (ou equivalente no padrão do repo), criada a partir da base atualizada, sem commits na `main`/`develop` e sem merge.
- [ ] A estrutura `assets/menu/`, `assets/sobre/` (com `avatares/`) e `assets/mockups/` está intacta: nada foi movido, renomeado ou criado.
- [ ] `pubspec.yaml` declara `assets/sobre/` **e** `assets/sobre/avatares/`, e **não** declara `assets/mockups/` nem as referências `menu-completo.png` e `preview-parallax.png`.
- [ ] O resultado confere visualmente com `assets/mockups/mock-tela-sobre.png` e `assets/mockups/mock-menu-com-sobre.png`.
- [ ] Com as camadas noturnas e os FX ausentes, a tela usa os fallbacks descritos, sem erro.

## Entrega

Ao terminar, envie um resumo contendo: **nome da branch e lista de commits**, arquivos criados e alterados, decisões de arquitetura tomadas (e por quê), dependências adicionadas, lista de assets ausentes que ficaram com placeholder, como ficou a declaração de assets no `pubspec.yaml`, quais fallbacks de assets ausentes estão ativos e como testar manualmente cada critério de aceite. Esse resumo deve servir diretamente como descrição do Pull Request.

**Lembretes finais:**

- Não faça commit na branch principal nem merge. Tudo fica em `feat/tela-sobre` aguardando revisão.
- A estrutura de assets já está pronta: `assets/menu/`, `assets/sobre/` e `assets/mockups/` (esta só como referência, fora do build). Não reorganize nada.
