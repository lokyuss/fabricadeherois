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
- [ ] InvasionService: chefão a cada 15 min, vida pelo número de jogadores, recompensa pelo dano
- [ ] Rankings (OrderedDataStore) e dados do Mural dos Descobridores
- [ ] MonetizationService: game passes e produtos de desenvolvedor

### loky
- [ ] Chefão (modelo, animações, barra de vida, aviso de 60 s)
- [ ] Mural dos Descobridores no lobby e tela de rankings
- [ ] Loja de Robux (tela)
- [ ] Polimento: sons, partículas, ícone, miniaturas e descrição na página do jogo

### Juntos
- [ ] Questionário de classificação etária do Roblox
- [ ] Publicar o jogo

## Fase 4: Depois do lançamento

| Tarefa | Quem |
| --- | --- |
| Caminho do Herói ou do Vilão (regras e fusões exclusivas) | Davyd |
| Visual de cada lado e telas de escolha | loky |
| Novos heróis a cada 2 semanas (receitas e balanceamento) | Davyd |
| Modelos e efeitos dos novos heróis | loky |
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
| `Rebirth` | cliente → servidor | nada. Custo: `Config.RebirthCost(rebirths)`; espaços de herói: `Config.HeroSlots(rebirths)` (funções em `Config.luau`, a tela pode usar) |
| `UnlockZone` | cliente → servidor | `zone: number` (sempre `maxZone + 1`). Custo: `Config.ZoneUnlockCost[zone]` |
| `DataChanged` | servidor → cliente | perfil visível: `{ energy, gems, fragments, powers, heroes, equipped, rebirths, discoveries, maxZone, heroInfo }`. `maxZone` = maior zona aberta; `heroInfo` = `{ [heroId] = { name, rarity } }` só dos heróis que o jogador tem ou já descobriu |
| `Discovery` | servidor → todos | `{ kind: "global" \| "server", heroId, heroName, rarity, playerName }` |
| `InvasionState` | servidor → todos | `{ state: "warning" \| "started" \| "ended", endsAt: number? }` |

## Nomes no mapa

O código procura estas peças pelo nome exato. Quem montar o mapa usa estes nomes. Quem quiser mudar algum avisa o outro antes.

| Caminho no Studio | O que é |
| --- | --- |
| `Workspace > Zona1` (Folder) | Pasta da zona 1 |
| `Workspace > Zona1 > TrainPoint` (Part ancorada) | Ponto de treino |
| `Workspace > Zona1 > ShopPoint` (Part ancorada) | Ponto da loja, abre a tela quando o jogador chega perto |
| SpawnLocation | Onde o jogador nasce (qualquer lugar da zona 1) |
| `Workspace > Zona2` (Folder) | Pasta da zona 2 |
| `Workspace > Zona2 > ShopPoint` (Part ancorada) | Loja da zona 2 (vende os poderes com `zone = 2` no `Powers.luau`) |
| `Workspace > Zona2 > Ponte` (Part ancorada) | Ponte que leva até a zona 2 |
| `Workspace > Zona2 > Portao` (Part ancorada) | Portão na entrada da zona 2 |
| `Workspace > Zona3` (Folder) | Pasta da zona 3 |
| `Workspace > Zona3 > ShopPoint` (Part ancorada) | Loja da zona 3 (vende os poderes com `zone = 3` no `Powers.luau`) |
| `Workspace > Zona3 > Ponte` (Part ancorada) | Ponte que leva até a zona 3 |
| `Workspace > Zona3 > Portao` (Part ancorada) | Portão na entrada da zona 3 |

A loja abre em qualquer `ShopPoint` dentro de uma pasta `Zona<N>`, com os poderes daquela zona. Zona nova segue o mesmo padrão de nomes.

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
