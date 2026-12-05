# Plano da dupla: quem faz o quê

| Quem | Parte | Pasta principal |
| --- | --- | --- |
| **Davyd** | Servidor e dados: regras do jogo, economia, fusão, descoberta, salvamento | `src/server`, `src/serverdata`, `src/shared/data` |
| **loky** | Interface e mapa: telas, efeitos, sons, mapa e visual dos heróis | `src/client`, Studio (Team Create) |

Os dois trabalham ao mesmo tempo sem esperar um pelo outro. O que liga as duas partes é o **contrato dos Remotes** (mais abaixo): o Davyd garante que o servidor manda e recebe exatamente aquilo, e o loky monta as telas contando com isso.

## Fase 1: Fundação (semanas 1 e 2)

**Objetivo:** o jogador entra, clica para treinar, a Energia sobe, compra Fogo e Gelo, sai e volta sem perder nada.

### Davyd
- [x] DataService: carregar e salvar o perfil (ProfileStore), com perfil inicial zerado
- [x] EconomyService: Remote `Train` dá Energia (com limite de cliques por segundo)
- [x] EconomyService: Remote `BuyPower` confere preço e zona e entrega o poder
- [x] Enviar `DataChanged` sempre que o perfil mudar
- [x] Testar: sair e entrar de novo mantém Energia e poderes

### loky
- [x] Ligar o Team Create e montar a zona 1 do mapa (spawn, ponto de treino, loja)
- [x] HudController: contador de Energia e Gemas, atualizado pelo `DataChanged`
- [x] Botão/ponto de treino que dispara `Train`, com número subindo e partícula
- [x] Tela da loja da zona 1 (Fogo, Gelo, Vento) que dispara `BuyPower`
- [x] Sons curtos de clique e de compra (provisórios)

**Portão:** os dados salvam sem perda. Os dois testam juntos num servidor com 2 jogadores.

## Fase 2: Fusão e descoberta (semanas 3 e 4)

**Objetivo:** fundir poderes, ganhar heróis e ver o anúncio dourado quando alguém descobre primeiro.

### Davyd
- [x] Completar `Fusions.luau` com os 30 heróis da versão 1
- [x] FusionService: Remote `Fuse` (valida, cobra a taxa, devolve metade se for inválida)
- [x] DiscoveryService: registro global com `UpdateAsync` + anúncio via MessagingService (falta testar entre 2 servidores no jogo publicado)
- [x] Descoberta do servidor (anúncio menor) e título de descobridor no perfil
- [x] Remote `EquipHero` e multiplicador dos heróis equipados no ganho
- [x] Rebirth (zera moedas e poderes, mantém heróis e descobertas)
- [x] Abrir zonas pelo portão (Remote `UnlockZone`) e treino só em zona aberta
- [x] `maxZone` e `heroInfo` no `DataChanged` (nomes dos heróis não somem ao sair e voltar)

### loky
- [ ] FusionUI: tela do Fusionador (escolher 2 ou 3 itens e pedir a fusão)
- [ ] NotebookUI: Caderno de Fusões com silhuetas "???" dos que faltam
- [ ] AnnounceUI: faixa dourada de descoberta global e faixa menor do servidor
- [ ] Tela de heróis com botão de equipar
- [ ] Aura dourada e ficha "Descoberto por" no herói
- [ ] Zonas 2 e 3 do mapa e a tela de rebirth

**Portão:** teste fechado com uns 10 amigos. Se a descoberta não empolgar, ajustar antes da fase 3.

## Fase 3: Lançamento (semanas 5 e 6)

### Davyd
- [x] InvasionService: chefão a cada 15 min, vida pelo número de jogadores, recompensa pelo dano
- [x] Rankings (OrderedDataStore) e dados do Mural dos Descobridores
- [x] MonetizationService: game passes e produtos de desenvolvedor (testado no Studio com os atalhos; falta criar os ids no Dashboard depois de publicar)

### loky
- [ ] Chefão (modelo, animações, barra de vida, aviso de 60 s)
- [ ] Mural dos Descobridores no lobby e tela de rankings
- [ ] Loja de Robux (tela). Abre a compra com `MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.X)` / `PromptProductPurchase(player, Config.Products.X)`; id 0 = ainda não criado (esconder ou desativar o botão). Tag VIP: atributo `VIP` no Player
- [ ] Polimento: sons, partículas, ícone, miniaturas e descrição na página do jogo

### Juntos
- [ ] Questionário de classificação etária do Roblox
- [ ] Publicar o jogo

## Fase 4: Depois do lançamento

| Tarefa | Quem |
| --- | --- |
| Caminho do Herói ou do Vilão (regras e fusões exclusivas) | Davyd (feito: `heroi-vilao`) |
| Visual de cada lado e telas de escolha | loky |
| Novos heróis a cada 2 semanas (receitas e balanceamento) | Davyd (lote 2 pronto: `herois-lote-2`, liga com `Config.ActiveHeroBatch = 2`) |
| Modelos e efeitos dos novos heróis | loky |
| Recompensa diária, ganho offline e missões do dia (servidor) | Davyd (feito: `retencao`, combinar com o loky) |
| Telas da diária, das missões e do aviso de ganho offline | loky |
| Eventos de fim de semana | Os dois |

## Contrato dos Remotes

Os nomes ficam em `src/shared/Remotes.luau`. Os dados que cada um leva estão abaixo. Quem quiser mudar algo aqui avisa o outro antes.

| Remote | Direção | Dados |
| --- | --- | --- |
| `Train` | cliente → servidor | nada |
| `BuyPower` | cliente → servidor | `powerId: string` |
| `Fuse` | cliente → servidor | `ingredients: { string }` (2 ou 3 ids de poderes/heróis) |
| `FuseResult` | servidor → cliente | deu certo: `{ success = true, heroId, heroName, rarity, isNew, fee }`; não deu: `{ success = false, reason = "invalid" \| "noEnergy" \| "missing", fee?, refunded? }` |
| `EquipHero` | cliente → servidor | `heroId: string`, `equip: boolean` |
| `Rebirth` | cliente → servidor | nada. Custo: `Config.RebirthCost(rebirths)`; espaços de herói: `Config.HeroSlots(rebirths, temEspacoExtra)`, com `temEspacoExtra = table.find(passes, "EspacoExtra") ~= nil` (funções em `Config.luau`, a tela pode usar) |
| `UnlockZone` | cliente → servidor | `zone: number` (sempre `maxZone + 1`). Custo: `Config.ZoneUnlockCost[zone]` |
| `DataChanged` | servidor → cliente | perfil visível: `{ energy, gems, fragments, powers, heroes, equipped, rebirths, discoveries, maxZone, heroInfo }`. `maxZone` = maior zona aberta; `heroInfo` = `{ [heroId] = { name, rarity } }` só dos heróis que o jogador tem, já descobriu ou recebeu como dica. Também: `side` (`"Heroi"`, `"Vilao"` ou nil), `daily = { claimedToday, streak, nextDay }` (nextDay = posição 1 a 7 da próxima recompensa), `quests = { { id, text, goal, gems, progress, claimed } }` (missões do dia), `heroCount = { total, byRarity = { [raridade] = n } }` (quantos heróis existem nos lotes lançados, para as silhuetas do Caderno; inclui os exclusivos dos dois lados), `passes` (lista de game passes, ex.: `{ "EnergiaX2", "VIP" }`), `boostEndsAt` (`os.time()` em que o Boost 2x acaba; 0 ou passado = sem boost) e `hints` = `{ [heroId] = { ingredients = { ids }, condition? } }` (receitas reveladas por Dica) |
| `Discovery` | servidor → todos | `{ kind: "global" \| "server", heroId, heroName, rarity, playerName }` |
| `InvasionState` | servidor → clientes | `{ state = "warning", startsAt }`, `{ state = "started", health, maxHealth, endsAt }`, `{ state = "health", health, maxHealth }` (até 4/s), `{ state = "ended", defeated, reward? }` com `reward = { energy, fragments, sombra, damage, top }` só para quem participou |
| `AttackBoss` | cliente → servidor | nada. Vale só perto do chefão (`Config.BossAttackRange`) e durante a invasão |
| `Leaderboards` | servidor → clientes | `{ mural = { { name, heroName, rarity, time } }, discoverers = { { name, value } }, energy = { { name, value } } }`. Mural: últimos 20 descobridores globais, mais recente primeiro; rankings: top 10. Chega ao entrar, a cada 60 s e a cada descoberta global |
| `ChooseSide` | cliente → servidor | `side: "Heroi" \| "Vilao"`. Liberado com `Config.SideUnlockRebirths` rebirths; a primeira escolha é grátis, trocar custa `Config.SideSwitchGems` Gemas. O lado volta no `DataChanged` (`side`). Herói: multiplicador x`Config.HeroSideMultiplier`. Vilão: taxa de fusão com desconto (`Config.FeeForSide(taxa, side)`, a tela usa para mostrar o valor) e Fragmentos da invasão x`Config.VillainFragmentMultiplier`. Heróis exclusivos têm `side` no `heroInfo` |
| `ClaimDaily` | cliente → servidor | nada. Uma vez por dia (vira à meia-noite de Brasília). Recompensas em `Config.DailyRewards` (7 dias; perder um dia volta ao 1) |
| `ClaimQuest` | cliente → servidor | `index: number` (posição da missão em `quests`). Só se `progress >= goal` e ainda não resgatou |
| `Rewards` | servidor → cliente | `{ kind = "offline", energy, seconds }` (ao entrar, se ficou mais de `Config.OfflineMinMinutes` fora), `{ kind = "daily", day, gems?, energy?, boostSeconds? }`, `{ kind = "quest", id, gems }` |
| `UseGems` | cliente → servidor | `item: "Dica" \| "Boost"`. Preço: `Config.HintGemCost` / `Config.BoostGemCost` |
| `ShopResult` | servidor → cliente | `{ item, ok, reason?, heroId?, heroName?, amount? }`. `item` = chave do passe ou produto (`Config.GamePasses` / `Config.Products`), ou `"Dica"`/`"Boost"` da loja de Gemas. `reason`: `"noGems"`, `"noHint"` (nenhum herói para revelar; se foi com Robux, `ok = true` e `amount` = Gemas dadas no lugar). `amount`: Gemas, Energia ou segundos de Boost |

## Nomes no mapa

O código procura estas peças pelo nome exato. Quem montar o mapa usa estes nomes. Quem quiser mudar algum avisa o outro antes.

| Caminho no Studio | O que é |
| --- | --- |
| `Workspace > Zona1` (Folder) | Pasta da zona 1 |
| `Workspace > Zona1 > TrainPoint` (Part ancorada) | Ponto de treino |
| `Workspace > Zona1 > ShopPoint` (Part ancorada) | Ponto da loja, abre a tela quando o jogador chega perto |
| SpawnLocation | Onde o jogador nasce (qualquer lugar da zona 1) |
| `Workspace > Arena` (Part ancorada) | Onde o chefão aparece, em cima dela. O servidor cria a peça `Workspace > Chefao` (atributos `Health` e `MaxHealth`) durante a invasão |

Enquanto o servidor de uma tarefa não estiver pronto, o loky pode testar a tela disparando dados falsos no próprio cliente, no formato acima.

## Como trabalhar

1. Antes de começar: `git pull` no `main` e criar um branch com o nome da tarefa (`git checkout -b loja-zona-1`).
2. Abrir a conversa com o Claude dizendo a tarefa. O Claude lê o `CLAUDE.md` e segue as regras do projeto.
3. Testar no Studio com `rojo serve` ligado.
4. Fazer commit, enviar o branch e abrir um pull request. O outro testa e aprova.
5. Marcar a tarefa como feita neste arquivo, no mesmo pull request.

**Team Create e Rojo:** o Team Create só aceita um Rojo conectado por vez. Para testar código de um branch, cada um usa uma cópia local (`rojo build -o teste-<nome>.rbxl`, ou Arquivo > Salvar como arquivo local). O lugar do Team Create fica para o mapa e para testar juntos o código do `main`.

**Trocar de branch sem travar o Rojo:** o Rojo 7.7.0 trava quando o `git checkout` apaga uma pasta que ele está vigiando. Sempre nesta ordem: Ctrl+C no terminal do `rojo serve` → `git checkout <branch>` → `rojo serve` de novo → Connect no Studio.

**Combinado da dupla:** uma conversa rápida (pode ser no Discord) no início de cada semana para ver o que cada um vai pegar e o que travou.
