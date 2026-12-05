# Fábrica de Heróis: regras do projeto

Jogo do Roblox feito em dupla, os dois usando o Claude. Responda sempre em português.

## O jogo em uma frase

Simulador de farm em que o jogador funde poderes para criar heróis. A primeira pessoa do mundo a descobrir uma fusão fica com o nome gravado nela para sempre.

## Regras de propriedade intelectual

- Universo 100% original. Nunca use nomes, personagens, logos ou visuais da Marvel, DC ou de outra marca registrada.

## Estrutura (Rojo)

- `src/server` → ServerScriptService. Serviços em `services/`, iniciados por `Main.server.luau`. Bibliotecas de terceiros em `packages/` (ProfileStore; não editar). Modelo do perfil do jogador em `data/ProfileTemplate.luau`.
- Dados do jogador: sempre pelo `DataService` (`Get`, `Update`, `PlayerLoaded`). Nenhum outro serviço acessa DataStore de perfil diretamente.
- `src/serverdata` → ServerStorage. `Fusions.luau` (receitas) fica aqui e NUNCA vai para o cliente.
- `src/shared` → ReplicatedStorage. `data/Powers.luau`, `data/Config.luau`, `Remotes.luau`.
- `src/client` → StarterPlayerScripts. Controllers de interface em `controllers/`.
- O mapa, os modelos e a interface visual ficam no Studio (Team Create), não no Git.

## Padrão dos serviços e controllers

- Cada serviço é um ModuleScript que retorna uma tabela com `Init()` (prepara, sem depender de outros) e `Start()` (começa a rodar, pode usar outros serviços).
- `Main.server.luau` chama `Init` de todos e depois `Start` de todos. O cliente segue o mesmo padrão em `Main.client.luau`.
- Números de balanceamento (preços, multiplicadores, tempos) ficam em `Config.luau`, nunca soltos no código.

## Segurança (obrigatório)

- O servidor é a única fonte da verdade. O cliente só mostra informações e faz pedidos.
- Nenhum valor de moeda, preço ou resultado de fusão vem do cliente.
- Todo RemoteEvent/RemoteFunction confere se o jogador tem o que diz ter e limita pedidos por segundo.
- O cliente só recebe as receitas de fusão que o jogador já descobriu.
- Registro global de descobertas: DataStore com uma chave por herói, gravado com `UpdateAsync` (só grava se estiver vazio). Anúncio entre servidores com `MessagingService`.

## Remotes

- Todos os nomes ficam em `src/shared/Remotes.luau`. É o contrato entre servidor e cliente: só mude depois de combinar com o outro.

## Divisão de trabalho

- Davyd: servidor e dados (DataService, EconomyService, FusionService, DiscoveryService, InvasionService, MonetizationService, Fusions, Config).
- loky: interface, mapa e efeitos (controllers do cliente, AnnounceUI, Studio).
- Tarefas de cada um por fase e o contrato dos Remotes (dados de cada um): `docs/PLANO-DA-DUPLA.md`. Siga esse contrato.
- Uma tarefa por branch. Pull request antes de juntar no `main`. Ao terminar uma tarefa, marque-a como feita no plano da dupla.

## Estilo de código

- Luau com `--!strict` no topo dos arquivos novos.
- Nomes de variáveis e funções em inglês. Comentários e textos do jogo em português.
- Uma tarefa por vez: teste no Studio antes de passar para a próxima.
