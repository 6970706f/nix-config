# Quickshell

A camada gráfica do desktop: barra, notch, painéis laterais, launcher, carrossel de wallpapers,
clipboard, calendário, notificações, diálogos, tela de bloqueio e o app de configurações. O Hyprland
continua responsável por janelas, workspaces, regras, monitores, animações do compositor e todos
os atalhos. O Quickshell é a interface, e os dois conversam por IPC.

## Estrutura

`config/` é copiado para o store. Cada diretório de topo é um módulo QML (`import qs.<dir>`):

| Diretório | Responsabilidade |
|---|---|
| `shell.qml` | Raiz fina: `Ipc`, `LockScreen`, popups de notificação, uma `Bar` e um `NotchWindow` por tela, e as janelas avulsas (só existem enquanto abertas) |
| `core/` | Núcleo, sem UI de funcionalidade. `Popups` (um popup aberto por vez), `PopupWindow` (painel preso à barra, com os cantos côncavos), `Notch` (o que o notch mostra: aba aberta, avisos, volume), `Screens` (o monitor focado, qual superfície está nele e se há tela cheia: ninguém mais lê `Hyprland.focusedMonitor`), `Windows` (configurações, carrossel, clipboard e diálogo de desligar), `Ipc.qml` (todos os alvos IPC) |
| `config/` | Configuração. `Host.qml` e `Schema.qml` são **gerados pelo Nix** e não existem no repositório. `Settings.qml` guarda as preferências de runtime |
| `style/` | Identidade visual. `Theme` (paleta do modo atual e tipografia), `Tokens` (tamanhos, raios, pesos, opacidades, durações), `Icons` (todos os glifos) |
| `components/` | Peças visuais reutilizáveis, que só dependem de `style/` |
| `services/` | Um singleton por domínio do sistema, compartilhado por todas as telas: `Network`, `BluetoothService`, `Battery`, `Brightness`, `AudioStatus`, `Media` (o player MPRIS em uso), `Displays`, `Weather`, `NotificationService`, `SystemMetrics`, `RecordingStatus`, `Session` (desligar, suspender…), `Applications` (o aplicativo da janela em foco), `Wallpapers`, `Clock` |
| `modules/<funcionalidade>/` | Views: `bar`, `notch`, `controlcenter` (painéis de internet, volume e central, com as páginas em `controlcenter/pages`), `calendar`, `launcher`, `wallpaper` (carrossel), `clipboard` (o histórico do cliphist), `dialogs` (desligar e "Keep these settings?"), `notifications`, `settings` (páginas em `settings/pages`), `lock` e `views` (as listas de rede e de som, iguais nos painéis, na central e nas configurações). Estado privado de uma funcionalidade fica nela (`LauncherHistory`, `FileIndex`, `Calculator`; os modos e as ações do launcher em `QueryModes.js`) |

As dependências vão numa só direção: modules → services/core/config/style/components.
Um módulo pode usar views de outro (a barra abre calendário, painéis e launcher; o notch e a
central mostram a lista de notificações), mas services, core e style nunca importam modules.

Um estado que mais de um módulo lê, ou que tem que ser o mesmo em todas as telas, é um
service. É o caso do Bluetooth: a operação em andamento (parear, conectar…) vale para a página
de qualquer monitor. A página só guarda o que é dela (aba, confirmação de esquecer).

`scripts/` (fora de `config/`) tem os scripts empacotados com `writeShellApplication`. No
store eles aparecem em `config/scripts/`, ao lado de links para os programas que o QML executa
diretamente (`nmcli`, `cliphist`, `hyprctl`, `systemctl`…). O QML sempre os chama por
`Quickshell.shellPath("scripts/<nome>")`, nunca pelo PATH do serviço.

## Nix → QML

`default.nix` gera:

- `config/Host.qml`: valores estruturais (`my.shellFonts`, `my.apps`, fuso, paletas, caminhos do
  estado do tema e do arquivo de preferências).
- `config/Schema.qml`: o esquema de `my.shell.settings` (`settings.nix`).
- `config/scripts/`: os scripts e as ferramentas.

A config é um caminho do store. O serviço systemd do usuário reinicia quando ela muda
(`X-Restart-Triggers`). O que foi aberto pelo launcher continua aberto (D20).

## Preferências de runtime (Settings)

São três camadas:

1. **Estrutural, só Nix:** `my.monitors` (alimenta kernel e weston), `my.font`,
   `my.shellFonts`, `my.apps`, paletas, binds e regras do Hyprland. Mudar exige rebuild.
2. **Declarada como sobrescrevível:** `my.shell.settings` em `settings.nix` define tipo,
   default, faixa/escolhas, grupo e rótulo. Estar ali é o que torna a chave editável. Cada
   grupo vira uma página do app de configurações, abaixo das cinco próprias: uma chave nova
   aparece nele sem código novo. Um grupo com o nome de uma das cinco aparece dentro dela (é o
   caso de "Notifications").
3. **Overrides do usuário:** `~/.config/quickshell-desktop/settings.json`, um arquivo comum
   que o Home Manager nunca gerencia (uma assertion garante isso).

O `Settings.qml` é o único que escreve esse arquivo. Ele:

- grava só as diferenças em relação ao default, então um default alterado no Nix continua
  valendo onde não foi sobrescrito;
- valida cada valor (tipo, faixa, escolhas, padrão). Um valor inválido vale o default e
  aparece em `problems`;
- preserva chaves que não conhece;
- acompanha edições à mão ao vivo;
- não toca num arquivo em que não pode confiar: JSON inválido ou versão mais nova que o build
  (depois de um rollback) deixam tudo somente leitura.

Os consumidores leem `Settings.values["<chave>"]` e reagem ao vivo. Fora do QML, o
`record.sh` pergunta pelo IPC (`settings get recording.encoder`) e usa o valor do Nix se o
shell não responder.

Mudou o significado de uma chave? Incremente `my.shell.settingsVersion` e escreva a migração
em `Settings.migrate()`.

## Contrato IPC

`qs ipc call <alvo> <função> [args]`, tudo em `core/Ipc.qml`:

| Alvo | Funções |
|---|---|
| `appLauncher` | `toggle()`, `open(query)` (`open wall` abre o carrossel e `open clip`, o clipboard), `query()`, `results()` |
| `controlCenter` | `toggle()`, `togglePage(page)` com `home`, `network`, `bluetooth`, `sound`, `system`, `battery`, `power` (abre o diálogo), `notifications` (abre a central); `openTab(page, tab)`, ex.: `openTab system disk`, `openTab home sound` (a gaveta), `openTab network SSID` |
| `notch` | `toggle(tab)`, `open(tab)` com `panel`, `notifications` ou `media` (sem player, abre `panel`), `close()`, `showVolume()`, `state()` |
| `media` | `toggle()`, `next()`, `previous()`, no player que o notch mostra |
| `calendar` | `toggle()` |
| `power` | `toggle()`, `open(action)`, `close()`, `focused()` (o que o Enter responderia). O diálogo sempre pergunta: nenhuma função desliga nada |
| `wallpaper` | `toggle()`, `next()`, `previous()`, `apply()`, `selected()` |
| `clipboard` | `toggle()`, `isOpen()` |
| `displays` | `list()`, `apply(monitor, modo, escala)`, `keep()`, `revert()`, `secondsLeft()`, `error()` |
| `shell` | `closePopups()` |
| `notifications` | `toggle()` (abre a aba do notch), `clearAll()`, `markAllRead()`, `toggleDoNotDisturb()`, `silence(horas)`, `isSilenced()`, `silencedUntil()` |
| `theme` | `toggle()`, `set(mode)`, `get()` |
| `recording` | `setActive(bool)` (o `record.sh` informa início e fim) |
| `lock` | `lock()`, `isLocked()` (só é `true` depois que o compositor confirma), `state()`, `abandon()`. Nenhuma função desbloqueia |
| `settings` | `get(key)`, `set(key, json)`, `reset(key)`, `list()`, `problems()`, `open()`, `openPage(page)`, `close()` |

Quem chama: o atalho SUPER (`appLauncher`), o `lock_cmd` do hypridle (`lock`), o `record.sh`
(`recording`, `settings`) e o harness de testes (todos).

O `qs ipc` lê um argumento que começa com `[` como uma lista de argumentos. Para passar um JSON
desses, comece com um espaço: `settings set launcher.searchDirectories ' ["~/Documents"]'`.

## Tokens visuais

Tudo é preto, branco e cinza neutro. As cores vêm de `Theme`, e a paleta vem de
`home/theme/themes/<modo>.json`. Os preenchimentos sobem um degrau por nível: `background`,
`card`, `cardHover`, `control`. O item escolhido usa `accent` com `accentText`. O que fica direto
sobre o wallpaper (barra, carrossel) é branco nos dois modos, sobre um degradê
escuro.

Um valor vira token em `Tokens` quando vários componentes o usam: escala tipográfica, pesos,
raios, alturas, borda de 1px, opacidade de desabilitado e durações de animação. Um tamanho que
pertence a um único componente vira uma propriedade nomeada no topo do arquivo dele.
Espaçamento de layout (margens, gaps) fica local.

**Cantos.** Arredondados, com um raio por tipo de peça: diálogo 28, painel 26, folha (notch,
resultados) 20, bloco 19, cartão 18, linha 14, campo 12. Botões são pílulas ou círculos
(`height / 2`). Uma superfície presa a uma borda da tela (notch, painéis) encontra essa
borda com um `ConcaveCorner`.

**Fontes.** Lexend no texto e Material Symbols Rounded nos ícones (`my.shellFonts`). O resto do
sistema continua com `my.font`. O glifo é o nome da ligadura (`Icons.wifi4` = `"wifi"`), sempre
com `Text.NativeRendering`; preenchido é o eixo `FILL`, por `Icon.filled`.

**Animação.** Duas durações com a mesma curva: 70 ms para cor e opacidade (`FadeAnimation`,
`ColorFade`), 130 ms para abrir, fechar e mover (`MoveAnimation`). Nada passa disso. Uma
superfície que cresce (o notch) tem a janela no maior tamanho e anima só o item dentro
dela, com a máscara de cliques na forma visível.

Não nomeie propriedades `on<Maiúscula>` (ex.: `onAccent`). O QML as lê como handler de sinal
e o binding nunca reavalia.

## Testes

`tests/` cria `qs-test-<host>`. Ele roda a config construída num sway headless isolado:
HOME, XDG e D-Bus de sessão próprios, sem barramento de sistema, e `theme-core` e
`settings.json` apontados para o sandbox. Nunca toca na sessão real e nunca usa ydotool.

```
nix run .#qs-test-desktop -- verify [PARTE…]     # carrega, chama todo alvo IPC, usa o shell com teclado e mouse, falha com erro de QML
nix run .#qs-test-desktop -- shoot DIR [MODO…]    # captura cada cena (padrão: dark light)
nix run .#qs-test-desktop -- compare A B         # compara pixel a pixel
nix run .#qs-test-desktop -- --config DIR shoot … # outra build (ex.: de uma revisão antiga)
```

As partes do `verify` (`surfaces`, `launcher`, `wallpaper`, `thumbnails`, `clipboard`, `settings`,
`displays`, `notifications`, `notch`, `media`, `lock`, `screens`) e os grupos de cenas do `shoot`
rodam ao mesmo tempo, cada um no próprio sandbox. `QS_TEST_SCENES=REGEX` limita as cenas,
`QS_TEST_NOMASK=1` tira as máscaras e `QS_TEST_KEEP=1` guarda o diretório com os logs.

O que chegaria à máquina é trocado por imitações em `tests/fakes` (nmcli, hyprctl, awww,
systemctl, systemd-run, loginctl, xdg-open e os `my.apps`), que guardam estado e anotam o que
foi chamado. O bloqueio pergunta a um PAM do sandbox, com senha própria, e nunca à conta real.
Os players de mídia são o `tests/player.py`, no D-Bus do sandbox, e fazem o que o harness
mandar. O áudio é um PipeWire à parte, só com dispositivos virtuais. O teclado é o `wtype` e o
mouse é o `tests/pointer.c`; os dois ficam ligados a sessão inteira, porque sem dispositivo o
sway tira o foco e o hover.

O que o harness faz para as capturas saírem determinísticas:

- Áreas que mudam sozinhas são mascaradas: relógios, calendário, números de CPU/memória/disco,
  cursores piscando e o ícone de busca de redes. O libfaketime trava o Quickshell, então não dá
  para congelar o relógio.
- Sem barramento de sistema, Bluetooth e bateria aparecem como indisponíveis, sempre iguais.
- A busca de arquivos só olha o HOME do sandbox.

O que ele não cobre: workspaces (não há Hyprland) e estados com dispositivos reais (Bluetooth,
bateria, brilho, Wi-Fi, troca de resolução). Isso se confere ao vivo.

Uma refatoração deve sair com `compare` idêntico à captura anterior. Uma diferença de centésimos
de pixel na borda do campo do launcher é ruído do renderizador (1 ou 2 níveis em 255). Mudança
visual intencional é declarada no commit.

## Decisões

**D1. Matugen fora.** As paletas fixas dark/light são a identidade visual. O tema continua
podendo receber outra fonte de paleta no futuro, mas cor derivada do wallpaper seria um
redesign.

**D2. Configurações no mesmo processo.** O app é uma `FloatingWindow` do próprio shell
(`modules/settings`), aberta por `settings open` ou digitando "settings" no launcher. Ele
reaproveita componentes, tema e serviços já carregados. Um segundo processo duplicaria tudo
isso.

**D3. IPC em vez de GlobalShortcut.** Os atalhos ficam no Hyprland, onde funcionam mesmo com o
shell caído e com a tela bloqueada (`locked = true`). Eles chamam `qs ipc`, que também serve
aos scripts e ao harness. Só vale migrar para `GlobalShortcut` se a latência do launcher
incomodar depois de medida.

**D4. Rede via nmcli, não `Quickshell.Networking`.** O módulo nativo (0.3.0) não expõe o
endereço IP nem permite fixar o BSSID, e a página de rede usa os dois. Ficou um único serviço
(`services/Network`), atualizado pelos eventos do `nmcli monitor`. Antes eram duas
implementações independentes. A senha só passa pelo stdin.

**D5. Bateria via UPower.** Usa eventos em vez de polling, só considera a bateria do laptop e
informa o tempo restante. Exige `services.upower.enable`. No desktop ela simplesmente não
aparece.

**D5b. Brilho via brightnessctl, só com backlight.** `services/Brightness` usa as mesmas flags
das teclas de brilho (`-e4 -n2`), então o slider e as teclas seguem a mesma curva. A escrita
passa pelo logind. Sem backlight (caso do desktop) o brightnessctl falha e o slider, que fica
abaixo do volume na central, não aparece. O sysfs não avisa mudanças, então a central relê o
valor a cada 2 s enquanto está aberta. DDC/CI no monitor do desktop ficou de fora (precisaria de
`hardware.i2c` e ddcutil).

**D6. hypridle mantido.** Ele cuida do `before_sleep_cmd` e do `inhibit_sleep`, que o
`IdleMonitor` do Quickshell não substitui. O `lock_cmd` tenta o bloqueio do Quickshell,
espera a confirmação do compositor e, se ela não vier, entrega para o hyprlock.

**D7. Agente Bluetooth em Python mantido.** O Quickshell não tem API de agente de
pareamento. Conectar e confiar agora usam a API nativa (`trusted`, `connect()`), sem
`bluetoothctl`.

**D8. Busca e varredura de wallpapers continuam com `find`.** São scripts simples, executados
quando o launcher ou o carrossel abrem e, para os wallpapers, também quando o shell inicia.
`FolderListModel` não traria ganho que justificasse reescrever a filtragem.

**D9. Estado de funcionalidade fica na funcionalidade.** `LauncherHistory`, `FileIndex` e
`Calculator` são singletons em `modules/launcher`. Eram cópias por tela que gravavam o mesmo
arquivo. Em `services/` fica só o que vários módulos usam.

**D10. Telas mudam só na sessão.** `my.monitors` também alimenta o `video=` do kernel e o SDDM,
então a mudança permanente é em `hosts/<host>/default.nix`, e a página diz isso.
`services/Displays` aplica com `scripts/monitor-mode` e, sem resposta em 15 s, reaplica o modo
anterior. Um `hyprctl reload` desfaria tudo o que mudou na sessão. A contagem fica no serviço, e
não na janela que perguntou. Só aparecem escalas que dão pixels inteiros, porque o Hyprland
recusa as outras.

**D11. Notificações sem ações.** O servidor anuncia `actionsSupported: false`. Clicar num aviso
só o dispensa, e na lista só o X e o "Clear all" fazem algo.

**D12. No notch, uma notificação por vez.** As críticas passam pelo não perturbe e vão para a
frente da fila. Se houver outras esperando, a crítica cede a vez depois da duração padrão e
volta, até ser dispensada. `notifications.position = corner` traz a pilha no canto.

**D13. O volume no notch só reage ao que vem de fora.** O serviço marca as escritas do próprio
shell, e o notch ignora essas, a carga inicial e a troca de saída.

**D14. Tela cheia desmonta o notch.** Uma superfície por cima, mesmo transparente, pode
impedir o jogo de ir direto para a tela. O notch volta só para notificação e volume. Janela
maximizada não conta como tela cheia.

**D15. O carrossel desenha a própria prévia.** O `awww` só é chamado ao aplicar, então Esc não
tem o que desfazer. O `awww query` diz em qual imagem começar. Ao aplicar, o carrossel some antes de
o `awww` responder, porque a prévia já é a imagem nova e cobriria a transição, que fica em
`scripts/wallpaper-apply`.

**D16. O bloqueio não espera por nada.** O `lock_cmd` dá 2 s antes de chamar o hyprlock, então a
tela aparece com a cor do tema e o wallpaper entra por cima. Uma versão pequena da imagem de
cada monitor fica carregada o tempo todo, e na prática ela já está lá no primeiro quadro. O
desfoque é feito uma vez e guardado em textura. Sem imagem, tudo funciona igual.

**D17. O que cobre a sessão bloqueada mora no próprio bloqueio.** Nenhuma outra janela aparece
por cima dele, por isso a pergunta de desligar é um `DialogCard` dentro da tela, o mesmo que o
`DialogWindow` usa. O Caps Lock é deduzido da primeira letra digitada, porque o Qt não informa o
estado no Wayland. O SDDM e o hyprlock ficam com o visual anterior.

**D18. Um player por vez, o que tocou por último.** `services/Media` é o único que fala com o
MPRIS. Vale o que começou a tocar por último e, se nada toca, o último pausado. Um player em
`Stopped` não conta, e o `playerctld` é ignorado porque só repete os outros. As teclas de mídia
continuam no `playerctl`, que escolhe por conta própria: com dois players abertos, podem agir em
outro. A capa vem do endereço que o player informa, então pode sair da internet.

**D19. Sobre a capa, o notch espera o clique.** No resto dele, passar o mouse já abre, em 50 ms.
Ali isso abriria Panel antes de dar tempo de clicar, e a capa leva a Media. Entrar por ela não
marca as notificações como lidas.

**D20. O que o launcher abre sai do serviço do shell.** Parar um serviço do systemd mata tudo o
que está no cgroup dele, e o rebuild reinicia o shell. Por isso o launcher abre cada coisa com
`systemd-run --user --scope`, num cgroup próprio. `KillMode=process` no serviço também salvaria
os aplicativos, mas deixaria para trás os processos do próprio shell, como o `nmcli monitor`.

**D21. Wallpaper em preto e branco: o `awww` recebe uma cópia cinza.** Com
`wallpaper.blackAndWhite` ligado, `scripts/wallpaper-gray` gera a cópia em
`~/.cache/quickshell-desktop/black-and-white/<brilho,contraste,tamanho>/<caminho do original>.png`.
Como o `awww` nunca recebe o original, a cor não aparece nem no login, antes de o shell carregar, e
o wallpaper continua lá quando o shell reinicia. O caminho da cópia diz qual é o original, então
`services/Wallpapers` não guarda estado: lê o `awww query`, devolve o original ao resto do shell e
reaplica se a opção ou o tema mudaram. O que o próprio shell desenha (carrossel, prévias, bloqueio)
usa `components/WallpaperEffect`, com a mesma conta. Os valores dos dois ficam em
`style/WallpaperFilter`. As cópias não expiram: uma só é apagada se o original sumir ou mudar de
data, ou se os valores ou o maior monitor de `my.monitors` mudarem. Um wallpaper animado fica parado
no primeiro quadro.

**D22. O carrossel abre miniaturas, não os wallpapers.** O Qt lê uma imagem por vez, começando pelo
último pedido, e guarda quase nada do que saiu da tela: com 27 wallpapers grandes, cada abertura
levava 2 s para encher os cartões. `scripts/wallpaper-thumbnails` deixa uma cópia de 436 px de altura
de cada um em `~/.cache/quickshell-desktop/wallpaper-thumbnails/436/`, com a mesma regra das cópias
cinza (as duas usam `scripts/wallpaper-copies.sh`): ela só é apagada se o original sumir ou mudar. O
script roda quando o shell inicia e a cada abertura, e faz só o que falta. Enquanto uma miniatura não
existe, o cartão usa o original. A prévia atrás dos cartões continua sendo o original.
