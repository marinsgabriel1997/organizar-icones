# Organizador de Ícones

Separa os ícones da área de trabalho do Windows em **seções** (Internet, Ferramentas, Jogos, Scripts…). Cada seção ganha um painel com título desenhado no papel de parede. A cada login, cada ícone volta para a sua seção, e um atalho novo vai sozinho para a seção certa.

![Área de trabalho organizada em seções no quarto esquerdo da tela](docs/area-de-trabalho-com-secoes.png)

<sub>Foto de fundo: Jonatan Pie, no Unsplash.</sub>

É **um script PowerShell**, sem programa para instalar e sem `.exe`. Funciona no Windows 10 e 11, com o Windows PowerShell que já vem no sistema.

---

## Sumário

1. [Instalação](#instalação)
2. [Uso no dia a dia](#uso-no-dia-a-dia)
3. [Configuração (arquivo do perfil)](#configuração-arquivo-do-perfil)
4. [Como funciona](#como-funciona)
5. [Problemas comuns](#problemas-comuns)
6. [Desinstalar](#desinstalar)

---

## Instalação

1. **Baixe o projeto** para uma pasta que não vai mudar de lugar (ex.: `C:\organizar-icones`). No GitHub: botão *Code → Download ZIP*, e extraia.
2. Na pasta, **clique com o botão direito em `organizar-icones.ps1` → *Executar com o PowerShell***.

Abre a janela do programa. Na primeira vez ele:

- cria na área de trabalho o atalho **Organizador de Ícones**, para abrir o programa depois (é o único atalho que ele põe na área de trabalho);
- guarda uma cópia do seu papel de parede e da posição atual dos ícones (para o **Voltar como era antes**);
- cria o perfil **Principal** a partir do exemplo e liga esse perfil à sua tela.

> O Windows pode bloquear scripts baixados da internet. Se aparecer um aviso, clique com o botão direito no arquivo → *Propriedades* → marque *Desbloquear*. Os atalhos rodam com `-ExecutionPolicy Bypass`, que libera **só este script, só naquela execução**: não muda nenhuma configuração do Windows.

---

## Uso no dia a dia

![Janela do Organizador de Ícones](docs/janela-principal.png)

- **Perfil** (no topo): qual perfil de seções vale nesta tela. Clique para trocar, criar um novo ou duplicar o atual (veja [Perfis e telas](#perfis-e-telas)).
- **Arrumar agora**: põe cada ícone na sua seção e redesenha os painéis no papel de parede.
- **Editar seções**: minimiza as janelas e abre o editor em tela cheia, por cima da sua área de trabalho:
  - clique e arraste num espaço vazio para criar uma seção e digite o nome;
  - arraste uma seção para mudar de lugar; puxe o canto de baixo à direita para mudar o tamanho;
  - clique duplo renomeia; com o botão direito dá para apagar ou marcar a seção que **recebe os ícones novos**;
  - tudo gruda nas células da grade da área de trabalho, então a seção fica exatamente onde os ícones vão ficar.
- **Gravar posição dos ícones**: depois de editar as seções, arraste os ícones de verdade para dentro dos painéis, na ordem que quiser, e clique aqui. O programa grava em que seção cada ícone fica e alinha tudo.
- **Arrumar ao iniciar o Windows**: liga ou desliga o arranjo automático a cada login.
- **Arrumar ícones novos sozinho**: com ele ligado, atalho novo que cai na área de trabalho (de um programa instalado, de um download) vai na hora para a seção dele, uns 2 segundos depois, sem reiniciar. Fica rodando escondido, sem janela, e volta sozinho a cada login.
- **Voltar como era antes**: os ícones voltam para onde estavam antes do primeiro uso, o papel de parede volta a ser o original e o arranjo automático (ao iniciar e de ícones novos) é desligado. Suas seções continuam guardadas.

![Editor de seções em tela cheia](docs/editor-de-secoes.png)

Com **Arrumar ícones novos sozinho** desligado, um ícone criado durante o dia vai para a sua seção no próximo login, ou quando você clicar em **Arrumar agora**.

### Perfis e telas

Um **perfil** é um conjunto de seções com nome ("Principal", "Notebook", "Jogos"…). Cada tela, ou seja cada resolução com sua escala (ex.: `3840x2160 125%`), tem um perfil ligado a ela, e o programa escolhe sozinho o perfil da tela de agora.

- **Cabe ou não cabe:** o tamanho do perfil é medido em células da grade, não em pixels. Um perfil cabe numa tela quando a grade dela tem colunas e linhas suficientes para todas as seções. Um perfil menor cabe numa tela maior (fica no canto de cima à esquerda); um maior não cabe numa menor e aparece apagado na lista, com o motivo.
- **Feito em:** cada perfil guarda a tela em que foi desenhado (ex.: `3840x2160 125%, grade 40x17`), mostrado no topo da janela e na lista.
- **Mudou a resolução ou trocou de monitor:** se a tela nova já tem perfil, ele é usado. Se não tem, ou se o perfil não cabe, o programa **não mexe nos ícones** e avisa na janela, para não embaralhar nada. Aí é só escolher um perfil que caiba, duplicar um ou criar um novo.
- Os perfis ficam em `perfis\<nome>.txt` e a ligação tela → perfil em `telas.txt`. Quem usava a versão anterior: o `secoes.txt` vira o perfil **Principal** sozinho, e o arquivo antigo fica guardado como `secoes.txt.antigo`.
- Por enquanto vale **uma tela por vez** (a tela principal). Duas telas ao mesmo tempo ainda não são suportadas.

---

## Configuração (arquivo do perfil)

Cada perfil é um arquivo `perfis\<nome>.txt`. O programa grava esse arquivo sozinho. Esta parte é para quem quiser editar à mão.

Cada seção é uma **tabelinha de ícones** com um título em cima. Você diz o tamanho dela e em que lugar da tela ela fica.

```ini
papel = papel-de-parede-original.jpg

[Internet]
largura = 5
altura = 2
coluna = 1
linha = 1
regra = Google Chrome.lnk
regra = Firefox.lnk

[Jogos]
largura = 5
altura = 6
coluna = 6
linha = 4
regra = *.url

[Outros]
largura = 10
altura = 2
coluna = 1
linha = 11
regra = *
```

### Tamanho da seção: `largura` e `altura`

Contados **em ícones**:

- `largura = 5`: cabem 5 ícones lado a lado;
- `altura = 2`: cabem 2 fileiras de ícones. O título fica numa faixa em cima, à parte.

A seção comporta `largura × altura` ícones (5 × 2 = 10). Os que não couberem ficam onde estavam e aparecem no `organizar-icones.log`.

### Lugar na tela: `coluna` e `linha`

São os números da **grade da tela**, contando a partir de 1 no canto de cima à esquerda:

- `coluna`: onde a seção começa, da esquerda para a direita;
- `linha`: onde fica o título da seção. Os ícones começam na linha de baixo.

O jeito fácil de acertar esses números é o **Editar seções**: você desenha a seção na tela e o programa grava `coluna`, `linha`, `largura` e `altura` sozinho.

Se uma seção sair da tela ou ficar em cima de outra, o `organizar-icones.log` avisa com o nome delas.

### Quais ícones entram: `regra`

Uma linha `regra =` para cada ícone ou grupo de ícones:

- Use o **nome do arquivo** do ícone, com a extensão: atalho de programa termina em `.lnk`, jogo da Steam em `.url`, pasta não tem extensão. O jeito fácil é não escrever nomes: arraste o ícone para o painel e clique em **Gravar posição dos ícones**.
- `*` vale "qualquer coisa": `*.url` pega todos os jogos da Steam, `Forza*.lnk` pega todo atalho que começa com "Forza".
- **Nome exato ganha de `*`**. Entre regras com `*`, vale a primeira seção do arquivo.
- Uma seção com `regra = *` recebe tudo o que não tem lugar. Essa regra é testada sempre por último.
- Dentro da seção, os ícones seguem a ordem das regras e depois a ordem alfabética.
- Atalho que abre um script (um `.lnk` que roda um `.cmd`, por exemplo) termina em `.lnk`, então `*.cmd` não o pega. Ponha o nome exato dele.

### Fundo: `papel`

A imagem de fundo dos painéis, no começo do arquivo. Pode ser o nome de um arquivo da pasta do projeto ou um caminho completo. Sem ela, o fundo é um degradê escuro.

---

## Como funciona

### Mover os ícones

O Windows guarda a posição dos ícones no registro, num formato binário sem documentação. Este projeto **não mexe no registro**: conversa com o Explorer pela mesma interface que ele usa para a área de trabalho (`IFolderView`), documentada pela Microsoft e explicada por Raymond Chen em [Manipulating the positions of desktop icons](https://devblogs.microsoft.com/oldnewthing/20130318-00/?p=4933):

- `GetItemPosition` lê onde está cada ícone;
- `SelectAndPositionItems` move o ícone;
- `SetCurrentFolderFlags` desliga o "Organizar ícones automaticamente", que embaralharia tudo de novo.

O PowerShell não consegue chamar essas interfaces sozinho. Por isso o script traz um trecho em C# dentro dele e o carrega com `Add-Type`, um recurso padrão do PowerShell. Nada é baixado nem instalado: o código todo está no próprio `organizar-icones.ps1`, legível.

### Painéis no papel de parede

Os painéis com título são desenhados **dentro da imagem do papel de parede**. Não existe janela por cima da área de trabalho. O script abre a imagem de fundo, ajusta à tela, desenha um retângulo escuro e semitransparente com o título de cada seção, salva como `papel-de-parede-com-secoes.jpg` e aplica. Como a imagem e os ícones usam a mesma grade, os ícones caem dentro dos painéis.

### Quando roda

A cada login, pelo atalho na pasta Inicializar. Ele espera a área de trabalho carregar, posiciona os ícones e refaz o papel de parede. E sempre que você clica em **Arrumar agora**.

Com **Arrumar ícones novos sozinho** ligado, um PowerShell sem janela fica de olho nas pastas da área de trabalho (a sua e a pública). Quando aparece um arquivo ou atalho novo, ele espera 2 segundos sem novidade e arruma os ícones, sem redesenhar o papel de parede. Ele é ligado por um segundo atalho na pasta Inicializar (`Organizador de Icones - arrumar icones novos.lnk`) e anota o número do processo em `vigia.pid`, para o programa conseguir desligá-lo.

### Comandos

```powershell
organizar-icones.ps1             # abre a janela do programa
organizar-icones.ps1 -Arrumar    # só arruma, sem abrir janela
organizar-icones.ps1 -Esperar    # arruma depois que a área de trabalho carregar (usado ao iniciar o Windows)
organizar-icones.ps1 -Vigiar     # fica rodando e arruma cada ícone novo na hora
```

---

## Problemas comuns

**Os ícones voltaram a se embaralhar.** Botão direito na área de trabalho → *Exibir* → veja se "Organizar ícones automaticamente" está ligado. O script desliga ao rodar, mas outro programa ou uma troca de resolução pode religar.

**Mudei a resolução ou a escala da tela.** Cabem mais ou menos ícones. Abra o **Editar seções**, ajuste as seções e salve.

**Um ícone foi para "Outros".** Nenhuma regra casou com o nome dele. Arraste o ícone para o painel certo e clique em **Gravar posição dos ícones**.

**Uma seção encheu.** O `organizar-icones.log` lista os ícones que não couberam. Aumente `largura` ou `altura`.

**Troquei o papel de parede pelo Windows e os painéis sumiram.** Eles fazem parte da imagem. Ponha a imagem nova em `papel =` e clique em **Arrumar**.

**Pisca uma janela azul ao clicar no atalho.** É o PowerShell abrindo minimizado; ele fecha sozinho.

**Mais de um monitor.** Não testado: o script considera só o monitor principal.

---

## Desinstalar

Na janela do programa, clique em **Voltar como era antes**: os ícones voltam para onde estavam, o papel de parede volta a ser o original e o arranjo automático é desligado. Depois apague o atalho **Organizador de Ícones** da área de trabalho e a pasta do projeto.
