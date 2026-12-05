# Fábrica de Heróis

Simulador de farm no Roblox em que o jogador funde poderes para criar heróis. Quem descobre uma fusão antes de todo mundo fica com o nome gravado nela para sempre.

## Primeira vez no PC

1. Instale o [Rokit](https://github.com/rojo-rbx/rokit) e, dentro desta pasta, rode `rokit install` (instala o Rojo na versão certa).
2. Rode `rojo plugin install` para instalar o plugin do Rojo no Roblox Studio.
3. Abra a pasta no VS Code e aceite as extensões recomendadas (Rojo e Luau LSP).

## Para trabalhar

1. `git pull` e crie um branch para a tarefa (`git checkout -b nome-da-tarefa`).
2. Rode `rojo serve` (ou "Start" na extensão do Rojo no VS Code).
3. No Studio, abra o jogo pelo Team Create, clique no plugin do Rojo e em **Connect**.
4. Ao terminar, faça commit, envie o branch e abra um pull request.

## Estrutura

| Pasta | Vai para | O que tem |
| --- | --- | --- |
| `src/server` | ServerScriptService | Lógica do jogo (serviços) |
| `src/serverdata` | ServerStorage | Dados secretos (receitas de fusão) |
| `src/shared` | ReplicatedStorage | Dados e config vistos pelos dois lados |
| `src/client` | StarterPlayerScripts | Interface e efeitos |

O plano completo do jogo está no documento de planejamento. As regras do código estão em `CLAUDE.md`.
