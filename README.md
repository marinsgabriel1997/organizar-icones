# Organizar ícones da área de trabalho

Separa os ícones da área de trabalho do Windows em **seções** (Internet, Ferramentas, Jogos, Scripts…). Cada seção ganha um painel com título desenhado no papel de parede. A cada login, o programa põe cada ícone de volta na sua seção, e um atalho novo vai sozinho para a seção certa.

Também tem um modo mais simples: gravar a posição exata de cada ícone e restaurá-la depois.

![Área de trabalho organizada em seções no quarto esquerdo da tela](docs/area-de-trabalho-com-secoes.png)

<sub>Foto de fundo: Jonatan Pie, no Unsplash.</sub>

Funciona no Windows 10 e 11. Não precisa instalar nada: o programa é compilado com o compilador C# que já vem no Windows.

---

## Sumário

1. [Como funciona](#como-funciona)
2. [Instalação](#instalação)
3. [Configuração (`secoes.txt`)](#configuração-secoestxt)
4. [Uso no dia a dia](#uso-no-dia-a-dia)
5. [Modo layout livre (posição exata)](#modo-layout-livre-posição-exata)
6. [Comandos](#comandos)
7. [Arquivos do projeto](#arquivos-do-projeto)
8. [Problemas comuns](#problemas-comuns)
9. [Desinstalar](#desinstalar)

---

## Como funciona

### Mover os ícones

O Windows guarda a posição dos ícones no registro (`HKCU\Software\Microsoft\Windows\Shell\Bags\1\Desktop\IconLayouts`), num formato binário sem documentação. Mexer ali é difícil e frágil, então este projeto **não usa o registro**.

O programa conversa direto com o Explorer pela mesma API que o Explorer usa para a área de trabalho (`IFolderView`). Ela está documentada pela Microsoft e foi explicada por Raymond Chen em
[Manipulating the positions of desktop icons](https://devblogs.microsoft.com/oldnewthing/20130318-00/?p=4933):

- `GetItemPosition` lê onde está cada ícone;
- `SelectAndPositionItems` move o ícone para um ponto;
- `SetCurrentFolderFlags` desliga o "Organizar ícones automaticamente", que embaralharia tudo de novo.

No Windows 11 a área de trabalho não usa mais a lista antiga (`SysListView32`), que programas mais antigos manipulavam por mensagens de janela. A rota pela API é a que funciona nas versões novas.

### Grade

Os ícones ficam numa grade de células. O programa mede o tamanho da célula com o Explorer. Por exemplo, numa tela 4K com escala de 125%, cada célula tem 95×122 pixels e a grade tem 40 colunas × 17 linhas. As seções são definidas em **células**, não em pixels: "coluna 0, linha 3, 5 de largura, 5 de altura".

### Painéis no papel de parede

Os painéis com título são desenhados **dentro da imagem do papel de parede**. Não existe janela nenhuma por cima da área de trabalho. O programa:

1. abre a sua imagem de fundo e ajusta o tamanho à tela, cortando as sobras;
2. desenha um retângulo arredondado escuro e semitransparente para cada seção, com o título e uma linha fina;
3. salva o resultado como `papel-de-parede-com-secoes.jpg` e aplica como papel de parede.

Os ícones são colocados nas células dentro de cada painel, começando na linha abaixo do título. Como a imagem e os ícones usam a mesma grade, tudo se encaixa.

### Para qual seção vai cada ícone

Cada seção tem uma lista de **regras de nome**:

- **Nome exato** (`Steam.lnk`) ganha de qualquer curinga.
- **Curingas** (`*.url`, `Forza*.lnk`) são testados na ordem das seções no arquivo, e vale a primeira que casar.
- Uma seção com `regra = *` no fim pega tudo o que sobrou.

Dentro da seção, os ícones seguem a ordem das regras e depois a ordem alfabética.

### Quando roda

O programa roda **a cada login no Windows**, por um atalho na pasta Inicializar. Ele espera a área de trabalho carregar, posiciona os ícones e refaz o papel de parede. Também dá para rodar na hora com `aplicar-secoes.bat`.

Ele **não fica vigiando** a área de trabalho: um atalho criado durante o dia aparece onde o Windows puser e só vai para a seção no próximo login, ou quando você rodar `aplicar-secoes.bat`.

---

## Instalação

1. **Baixe o projeto** para uma pasta fixa, que não vai mudar de lugar (ex.: `D:\organizar-icones`). Pelo GitHub: botão *Code → Download ZIP*, ou `git clone`.
2. **Compile**: dois cliques em `compilar.bat`. Isso gera:
   - `icones.exe`: versão com janela, para usar no terminal;
   - `icones-silencioso.exe`: versão sem janela, para a inicialização.
3. **Crie a sua configuração**: copie `secoes.exemplo.txt` para `secoes.txt` e ajuste (veja a [próxima seção](#configuração-secoestxt)).
4. **Teste**: dois cliques em `aplicar-secoes.bat`. Os ícones vão para as seções e o papel de parede muda.
5. **Ligue na inicialização**: clique com o botão direito em `instalar-na-inicializacao.ps1` e escolha *Executar com o PowerShell*. Isso cria o atalho `Organizar icones da area de trabalho` na pasta Inicializar (`shell:startup`).

> Antes de aplicar pela primeira vez, vale guardar como estão os ícones hoje:
> `icones.exe salvar layout-antes-das-secoes.txt`. Para voltar: `icones.exe restaurar layout-antes-das-secoes.txt`.

---

## Configuração (`secoes.txt`)

O arquivo é texto simples (UTF-8). Linhas que começam com `#` são comentários.

```ini
# Imagem de fundo (opcional; sem ela o fundo é um degradê escuro)
papel = C:\Users\voce\Pictures\fundo.jpg

[Internet]
area = 0 0 5 3
regra = Google Chrome.lnk
regra = Firefox.lnk

[Jogos]
area = 5 3 5 8
regra = Forza*.lnk
regra = *.url

[Scripts]
area = 0 14 10 3
regra = *.bat
regra = *.ps1

[Outros]
area = 0 11 10 3
regra = *
```

### `papel = caminho`

A imagem usada como fundo. Fica no começo do arquivo, antes de qualquer seção. Use uma **cópia** da imagem, não o `papel-de-parede-com-secoes.jpg`, senão os painéis se acumulam a cada aplicação.

Para descobrir qual é o papel de parede atual: `icones.exe info`.

### `[Nome da seção]`

Abre uma seção. O nome é o título que aparece no painel.

### `area = coluna linha largura altura`

Onde fica a seção, **em células da grade**, contando a partir de 0 no canto superior esquerdo.

- A **primeira linha** da área é a do título. Os ícones começam na linha seguinte.
- Cabem `largura × (altura − 1)` ícones. Os que não couberem são listados no `icones.log` e ficam onde estavam.
- Para saber o tamanho da grade da sua tela, rode `icones.exe info`. Ele mostra a área útil (sem a barra de tarefas) e o espaçamento. Colunas = largura útil ÷ espaçamento horizontal; linhas = altura útil ÷ espaçamento vertical.

Exemplo para deixar tudo no primeiro quarto da esquerda de uma grade de 40 colunas: use só as colunas 0 a 9.

### `regra = nome`

Qual ícone vai para essa seção. Pode repetir quantas vezes quiser.

- O nome é o **nome do arquivo** na área de trabalho, com a extensão: `Steam.lnk`, `Terraria.url`, `notas.txt`, `Nova pasta`.
- `*` vale qualquer sequência de letras, `?` vale uma letra só. Maiúsculas e minúsculas tanto faz.
- A Lixeira se chama `::{645FF040-5081-101B-9F08-00AA002F954E}`.
- Atalho para script (um `.lnk` que abre um `.cmd` ou `.ps1`) não é reconhecido pela extensão, porque o arquivo é `.lnk`. Nesse caso, ponha o nome exato dele na seção.

Para ver o nome exato de cada ícone: `icones.exe listar`.

Depois de editar, rode `aplicar-secoes.bat` para ver o resultado.

---

## Uso no dia a dia

| Quero… | Faço |
| --- | --- |
| Arrumar agora (ícone novo, mudei o `secoes.txt`) | atalho "Arrumar área de trabalho" (criado por `criar-atalho-arrumar.ps1`) ou `aplicar-secoes.bat` |
| Pôr um atalho em outra seção | edito a `regra =` no `secoes.txt` e rodo `aplicar-secoes.bat` |
| Mudar o tamanho ou o lugar de uma seção | edito a `area =` e rodo `aplicar-secoes.bat` |
| Trocar a imagem de fundo | mudo `papel =` e rodo `aplicar-secoes.bat` |
| Ver o que aconteceu no último login | abro `icones.log` |

---

## Modo layout livre (posição exata)

Se você prefere arrastar os ícones à mão e só quer que eles voltem para o mesmo lugar:

1. Arrume os ícones na tela.
2. Dois cliques em `salvar-layout.bat`. Isso grava `layout.txt` (o anterior vira `layout-anterior.txt`).
3. `restaurar-layout.bat` põe tudo de volta.

Para usar este modo na inicialização, edite o atalho na pasta Inicializar e troque os argumentos para:
`restaurar "C:\caminho\layout.txt" --esperar`.

`layout.txt` também é texto (`x<TAB>y<TAB>nome`, em pixels) e pode ser editado à mão. Ícones que não estão no arquivo ficam onde estão.

---

## Comandos

```
icones.exe info                                   mostra tela, grade e papel de parede atual
icones.exe listar                                 lista cada ícone com a posição em pixels
icones.exe secoes <secoes.txt> [--esperar] [--sem-papel]
icones.exe salvar <layout.txt>
icones.exe restaurar <layout.txt> [--esperar]
```

- `--esperar`: espera até 2 minutos a área de trabalho carregar, mais 5 segundos para o Explorer terminar de pôr os ícones. É o que a inicialização usa.
- `--sem-papel`: só move os ícones, sem refazer o papel de parede.

`icones-silencioso.exe` aceita os mesmos comandos, sem abrir janela. Tudo o que os dois fazem fica anotado em `icones.log`.

---

## Arquivos do projeto

| Arquivo | O que é |
| --- | --- |
| `icones.cs` | conversa com o Explorer: lê e move os ícones, salvar/restaurar |
| `secoes.cs` | seções: regras, grade e desenho do papel de parede |
| `compilar.bat` | gera `icones.exe` e `icones-silencioso.exe` |
| `secoes.exemplo.txt` | modelo de configuração |
| `aplicar-secoes.bat` | aplica as seções agora |
| `salvar-layout.bat` / `restaurar-layout.bat` | modo layout livre |
| `instalar-na-inicializacao.ps1` | cria o atalho na pasta Inicializar |
| `criar-atalho-arrumar.ps1` | cria na área de trabalho o atalho "Arrumar área de trabalho", que aplica as seções na hora, sem abrir janela |
| `ferramentas\print-da-area-de-trabalho.ps1` | mostra a área de trabalho por um instante e tira um print (para conferir) |
| `ferramentas\alvos-dos-atalhos.ps1` | mostra para onde aponta cada atalho (útil para achar atalhos de scripts) |

Ficam só na sua máquina, fora do git: `secoes.txt`, `layout*.txt`, `icones.log`, as imagens geradas e os `.exe`.

---

## Problemas comuns

**Os ícones voltaram a se embaralhar.** Clique com o botão direito na área de trabalho → *Exibir* e veja se "Organizar ícones automaticamente" está ligado. O programa desliga ao rodar, mas outro programa ou uma troca de resolução pode religar.

**Mudei a resolução ou a escala da tela.** A grade muda. Rode `icones.exe info`, ajuste as `area =` e aplique de novo.

**Um ícone foi para "Outros".** Nenhuma regra casou com o nome dele. Veja o nome exato com `icones.exe listar` e adicione a regra na seção certa.

**Uma seção encheu.** O `icones.log` lista os ícones que não couberam. Aumente a `area =` da seção.

**Troquei o papel de parede pelo Windows e os painéis sumiram.** Eles fazem parte da imagem. Ponha a imagem nova em `papel =` e rode `aplicar-secoes.bat`.

**Mais de um monitor.** Não testado: o programa considera só o monitor principal.

---

## Desinstalar

1. Apague o atalho `Organizar icones da area de trabalho` da pasta Inicializar (tecle Win+R e digite `shell:startup`).
2. Se quiser os ícones como eram antes: `icones.exe restaurar layout-antes-das-secoes.txt`.
3. Volte o seu papel de parede pelas Configurações do Windows.
4. Apague a pasta do projeto.
