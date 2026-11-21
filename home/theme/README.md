# Theme Manager

Alterna o sistema inteiro entre `dark` e `light`. Existe um único estado global, e só o
controlador escreve nele. Os aplicativos seguem esse estado por meio de adaptadores, ou
lendo o estado diretamente.

```
 Quickshell (tile, IPC)     Terminal (themectl)
            \                    /
             v                  v
              theme-core (Core)
               | 1. trava (flock)
               | 2. grava ~/.local/state/theme-manager/current
               | 3. executa cada adaptador, isolado e com timeout
               | 4. registra tudo em ~/.local/state/theme-manager/log
               v
     adapters: gtk, vscode, ...  (um por app, independentes)

 Quickshell também observa o arquivo de estado e se redesenha sozinho.
```

## Estrutura

| Caminho | Responsabilidade |
|---|---|
| `default.nix` | Módulo do Home Manager: opções `my.theme.*`, empacota o core e o CLI e gera o registro de adaptadores |
| `core/theme-core.sh` | Controlador: estado, trava, execução dos adaptadores, log. Não sabe nada de apps específicos |
| `cli/themectl.sh` | CLI: só interpreta argumentos e formata o relatório do core |
| `adapters/<app>/` | Um adaptador: `default.nix` o registra e o script fica ao lado. `adapters/default.nix` importa cada um |
| `themes/<modo>.json` | Paletas: a única fonte de cores. Os scripts de gerenciamento não contêm cores |
| `themes/<app>.nix` | O que um app usa em cada modo (tema, cores derivadas da paleta). O adaptador recebe isso pelo Nix |

## Comandos

```
themectl dark      # grava dark e aplica em todos os adaptadores
themectl light     # grava light e aplica
themectl toggle    # inverte o modo atual
themectl status    # imprime o modo atual (só leitura)
```

`dark` e `light` sempre executam os adaptadores, mesmo quando o modo não muda. Isso serve
para ressincronizar; adaptadores bem-comportados respondem `unchanged` e não mexem em nada.

Códigos de saída: `0` = nenhum adaptador falhou, `2` = algum falhou (os outros foram aplicados
mesmo assim), `1` = erro do core (nada mudou), `64` = uso incorreto.

## Estado

- `~/.local/state/theme-manager/current`: uma linha, `dark` ou `light`. Fica fora do
  `/nix/store`, então sobrevive a reinícios e rebuilds. Sem esse arquivo, vale
  `my.theme.defaultMode`.
- É gravado com arquivo temporário + `rename`, então quem lê nunca vê metade de um valor.
- `set`/`toggle`/`apply` seguram um `flock` do início (ler o modo atual) ao fim (último adaptador).
  Duas trocas próximas são executadas em fila, e a última vence em todos os apps.
  `status` não precisa da trava.
- `log` guarda as últimas ~500 linhas: cada troca, o resultado de cada adaptador e o stderr
  deles.
- Em toda ativação do Home Manager (rebuild e boot), `theme-core apply` executa os adaptadores
  de novo com o modo atual, sem mudá-lo. Assim, uma configuração reescrita pelo rebuild volta
  a seguir o estado global, e o arquivo de estado passa a existir já no primeiro uso. Um módulo
  de app que regenera um arquivo editado por um adaptador roda antes dessa etapa
  (`lib.hm.dag.entryBefore [ "themeManager" ]`).

## Contrato dos adaptadores

Um adaptador é um executável que traduz o modo global para um app. O core o chama assim:

```
<adaptador> <modo>
  THEME_MODE=<modo>
  THEME_PALETTE=/nix/store/.../themes/<modo>.json
```

Ele deve:

- Aplicar o modo usando o mecanismo do próprio app, sem guardar uma preferência própria.
  O modo sempre chega do core.
- Ser idempotente: se o app já está no modo pedido, não fazer nada e sair com `10`.
- Não reiniciar o app sem necessidade.
- Imprimir, opcionalmente, uma linha de detalhe no stdout (a última linha é usada). Erros vão
  para o stderr, que acaba no log.
- Sair com o código que descreve o que **de fato** aconteceu:

| Código | Status | Significado |
|---|---|---|
| `0` | `applied` | O app já está exibindo o modo |
| `10` | `unchanged` | Já estava no modo; nada foi tocado |
| `11` | `pending` | Configuração gravada, mas só vale quando o app recarregar ou reiniciar |
| `12` | `skipped` | Não se aplica (app não instalado, sem sessão gráfica...) |
| outro | `failed` | Erro. Passar do `timeout` também conta como falha |

Gravar um arquivo de configuração é `pending`. Só vira `applied` quando o app está aberto e
recarrega esse arquivo sozinho.

## Adicionando um adaptador

1. Crie `adapters/<app>/<app>.sh` e, se o app tiver assets, `themes/<app>.nix`.
2. Registre em `adapters/<app>/default.nix`:

   ```nix
   { pkgs, ... }:
   {
     my.theme.adapters.<app> = {
       package = pkgs.writeShellApplication {
         name = "theme-adapter-<app>";
         runtimeInputs = [ pkgs.jq ];
         bashOptions = [ "nounset" "pipefail" ]; # o código de saída é o resultado
         text = builtins.readFile ./<app>.sh;
       };
       timeout = 10; # opcional, padrão 15s
     };
   }
   ```

3. Acrescente `./<app>` aos `imports` de `adapters/default.nix` e faça o rebuild. O registro
   é gerado pelo Nix, e o core passa a executar o adaptador. `adapters/vscode/` serve de
   exemplo completo.

Os nomes usam letras minúsculas, dígitos e `-`. A ordem de execução é alfabética, e nenhum
adaptador deve depender de outro.

## Adaptadores existentes

### VSCode (`adapters/vscode/`)

- **Dark:** Pitch Black, como vem na extensão. **Light:** Light Modern, com os fundos, textos,
  bordas, hovers e seleções da interface tirados de `themes/light.json`. As cores de sintaxe
  continuam as do tema. A tradução da paleta para as chaves do VSCode está em `themes/vscode.nix`.
- O adaptador é dono de duas chaves do `~/.config/Code/User/settings.json`:
  `workbench.colorTheme` e `workbench.colorCustomizations`. Ele não mexe no resto do arquivo e
  grava com troca atômica.
- O `settings.json` é um arquivo comum, não um link para o store. `home/vscode` o reescreve a
  cada rebuild a partir de `settings.nix`, mantendo os valores atuais das duas chaves de tema.
  Ajustes feitos pela interface do VSCode duram até o próximo rebuild. Uma assertion impede que
  essas duas chaves sejam definidas em `settings.nix`.
- Resultado: `applied` com o VSCode aberto, porque ele recarrega o `settings.json` e troca na
  hora. `pending` com ele fechado, porque o tema só vale quando ele abrir. `unchanged` se nada
  mudou. `failed` se o arquivo tiver comentários (JSONC), caso em que o adaptador não toca nele.

### GTK (`adapters/gtk/`)

- **Dark:** `Flat-Remix-GTK-White-Darkest` + `prefer-dark`. **Light:**
  `Flat-Remix-GTK-Black-Light` + `prefer-light` (`themes/gtk.nix`).
- O tema e a preferência saíram de `home/default.nix`, que agora só define ícones e cursor.
  O adaptador cuida de quatro coisas:
  1. **dconf** `org/gnome/desktop/interface` `gtk-theme` e `color-scheme`. Os apps GTK3
     abertos trocam na hora.
  2. **`gtk-3.0/settings.ini`, `gtk-4.0/settings.ini` e `.gtkrc-2.0`**, para apps que leem
     só o arquivo. Os três passam a ser arquivos comuns (os links do Home Manager estão
     desligados), com o texto que o Home Manager geraria mais a linha do tema.
  3. **`gtk-4.0/gtk.css`, `gtk-dark.css` e `assets`**, links para o `gtk-4.0` da variante.
     É o que faz apps GTK4/libadwaita usarem o Flat-Remix (o que o nwg-look fazia à mão).
- Os arquivos não levam a preferência claro/escuro (`gtk-application-prefer-dark-theme`). O
  GTK só a lê ao abrir o app, então um app aberto no modo escuro continuaria pedindo a
  variante escura e cairia no `gtk-dark.css` do Black-Light, que é cinza-azulado. Cada
  variante já é clara ou escura por si; a preferência fica só no `color-scheme` do dconf.
- Apps GTK4/libadwaita abertos só trocam quando reabertos: eles carregam o stylesheet uma
  vez, e sem um `xdg-desktop-portal` rodando não acompanham o `color-scheme` ao vivo. O
  resultado é `applied`, com esse aviso no detalhe.
- O nwg-look continua instalado, mas o que ele mudar em tema, nesses arquivos ou no dconf,
  é sobrescrito na próxima troca.

### Spotifast (`adapters/spotifast/`)

- Usa o mecanismo de temas do próprio Spotifast: um arquivo de paleta,
  `~/.config/spotifast/themes/Theme Manager.json`, que o adaptador reescreve com as cores
  do modo (`themes/spotifast.nix`). O arquivo aparece no seletor de temas do Spotifast como
  "Theme Manager".
- Para trocar de modo, o adaptador regrava só esse arquivo (com troca atômica) e chama
  `spotifast reload-themes`. A janela aberta troca na hora, sem parar a música. O
  `reload-themes` nunca abre o app; se ele falha, o Spotifast está fechado.
- Os botões e campos do Spotifast não têm contorno, só preenchimento. Por isso o `surface`
  dele usa o tom neutro `hover` da paleta, e as superfícies hover/active usam `raised` e
  `selected`. Janela, painéis e popups ficam no `background` puro, e a sombra fica
  transparente.
- O `settings.json` é do Spotifast, que o regrava a partir da memória. O adaptador só mexe
  nele para selecionar o tema (`custom_theme`), e só com o app fechado. Com o app aberto e
  outro tema selecionado, o resultado é `failed` com a instrução de escolher "Theme Manager"
  uma vez em Settings > Appearance > Theme. Depois disso, a seleção fica salva pelo próprio
  app.
- Resultado: `applied` se o Spotifast aberto recarregou, `pending` se ele está fechado e vale
  ao abrir, `unchanged` se a paleta já era essa.

### Vesktop (`adapters/vesktop/`)

- Usa um tema do Vencord: `~/.config/vesktop/themes/theme-manager.css`, que aparece em
  Settings > Vencord > Themes como "Theme Manager". O adaptador regrava o arquivo com o CSS do
  modo (troca atômica). O Vencord observa a pasta e restiliza a janela aberta na hora.
- A base é o [Midnight](https://github.com/refact0r/midnight-discord) do refact0r (MIT).
  Ele reorganiza o layout do Discord (painéis separados, bordas, barra superior enxuta) e
  aplica ~30 variáveis de cor aos tokens do Discord, tanto na classe clara quanto na escura.
  Assim, o modo vale seja qual for o tema escolhido dentro do Discord.
- `themes/vesktop.nix` gera um CSS por modo. Ele junta o cabeçalho "Theme Manager", o
  `build/midnight.css` fixado num commit (com hash, via `fetchurl`), as opções do Midnight nos
  valores padrão e as cores dele preenchidas com a paleta do modo. Os painéis ficam no fundo
  puro, separados por bordas de 1px. O texto principal usa `text`, ícones e canais usam
  `secondaryText`, timestamps e itens silenciados usam `mutedText`, e o acento é
  monocromático. Só os pontos de status (online, ausente, não perturbe) mantêm as cores.
- Depois do Midnight, `fixes` em `themes/vesktop.nix` corrige pontos que ainda ficavam
  cinzas ou ilegíveis: o botão Add Friend (fundo do modo e texto oposto), as pastas de
  servidor (só borda, ícone na cor do texto) e os blocos dos cards de Active Now (sem
  preenchimento). Os seletores usam o prefixo da classe (`[class*="addFriend_"]`), porque o
  sufixo com hash muda a cada atualização do Discord. Ali também ficam os ajustes de forma:
  a escala de cantos do Discord (`--radius-xs`…`--radius-xxl`, de 4px a 32px) reduzida para
  2–8px, mantendo os círculos (`--radius-round`), e nas opções do Midnight, `--gap` de 4px
  entre os painéis (o padrão é 12px).
- O Midnight marca com cores berrantes (`lime`, `magenta`, `yellow`…) os tokens que o autor
  acha que o Discord não usa mais. Alguns ainda são usados: a lupa da busca, por exemplo,
  ficava verde. `placeholders` em `themes/vesktop.nix` lê o CSS fixado, ignora os
  comentários e dá a cada um desses tokens uma cor neutra da paleta conforme o nome
  (ícone, texto, borda, preenchimento, overlay…). Na versão fixada são 138 tokens.
- O CSS do Midnight carrega, em tempo de execução, a fonte Figtree do Google Fonts e o ícone
  de lua do botão de DMs do site do refact0r.
- Para atualizar o Midnight, troque o commit e o hash em `themes/vesktop.nix`. Ele acompanha
  as mudanças de classes do Discord, então, se algo quebrar depois de uma atualização do
  Discord, o primeiro passo é subir esse commit.
- Para saber se o Vesktop está aberto, o adaptador lê o `SingletonLock` do Chromium
  (`<host>-<pid>`) e confere o processo. O `settings/settings.json` do Vencord só é editado
  (para pôr o tema em `enabledThemes`) com o app fechado. Com ele aberto e o tema desativado,
  o resultado é `failed` com a instrução de ativá-lo uma vez.
- Resultado: `applied` com o Vesktop aberto, `pending` fechado, `unchanged` se o CSS já era
  esse.

## Quickshell

O Quickshell é uma interface e não guarda estado próprio:

- O tile "Theme" e `qs ipc call theme toggle|set <modo>` chamam `theme-core`
  (`scripts/theme-core`).
- `Theme.qml` observa o arquivo de estado e muda o `mode` só quando o core o grava. Assim,
  trocas feitas pelo `themectl` também aparecem nele na hora.
- As cores vêm de `themes/<modo>.json`, pelo `Host.qml` que o Nix gera.

## Hyprlock

A tela de bloqueio normal é a do Quickshell (`modules/lock`), que segue o `Theme.qml` como o
resto do shell. O hyprlock é o reserva: o `lock_cmd` do hypridle (`lock-session`, em
`home/hyprland/default.nix`) só o executa quando o Quickshell não está rodando ou não
consegue que o compositor confirme o bloqueio em 2 s.

O hyprlock não tem adaptador, porque abre do zero a cada bloqueio. Em vez de um arquivo
reescrito a cada troca, ele consulta o estado global no momento em que abre:

- `programs.hyprlock.package` (em `home/hyprland/hyprlock.nix`) põe um wrapper em
  `bin/hyprlock`. O wrapper chama `theme-core get` e executa o hyprlock real com
  `--config` apontando para a config daquele modo. Todo bloqueio passa por
  `loginctl lock-session` → `lock_cmd`, então quando o hyprlock entra é sempre por esse
  wrapper.
- As duas configs são geradas pelo Nix a partir da paleta: mesmo layout, primeiro plano
  sobre o fundo com as mesmas transparências. Se o core falhar ou o modo for desconhecido,
  vale a config de `my.theme.defaultMode`.
- `~/.config/hypr/hyprlock.conf` continua sendo gerado, no modo padrão, para quem chamar o
  binário original sem o wrapper.
- Uma troca de modo feita com a tela bloqueada só aparece no próximo bloqueio.
