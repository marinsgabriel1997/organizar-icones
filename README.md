# Organizar ícones da área de trabalho

Separa os ícones da área de trabalho do Windows em **seções** (Internet, Ferramentas, Jogos, Scripts…). Cada seção ganha um painel com título desenhado no papel de parede. A cada login, cada ícone volta para a sua seção, e um atalho novo vai sozinho para a seção certa.

![Área de trabalho organizada em seções no quarto esquerdo da tela](docs/area-de-trabalho-com-secoes.png)

<sub>Foto de fundo: Jonatan Pie, no Unsplash.</sub>

É **um script PowerShell**, sem programa para instalar e sem `.exe`. Funciona no Windows 10 e 11, com o Windows PowerShell que já vem no sistema.

---

## Sumário

1. [Instalação](#instalação)
2. [Uso no dia a dia](#uso-no-dia-a-dia)
3. [Configuração (`secoes.txt`)](#configuração-secoestxt)
4. [Como funciona](#como-funciona)
5. [Problemas comuns](#problemas-comuns)
6. [Desinstalar](#desinstalar)

---

## Instalação

1. **Baixe o projeto** para uma pasta que não vai mudar de lugar (ex.: `C:\organizar-icones`). No GitHub: botão *Code → Download ZIP*, e extraia.
2. Na pasta, **clique com o botão direito em `organizar-icones.ps1` → *Abrir com* → Windows PowerShell**. Se preferir o terminal:
   ```powershell
   powershell -ExecutionPolicy Bypass -File C:\organizar-icones\organizar-icones.ps1 -Instalar
   ```

A instalação:

- cria o `secoes.txt` a partir do exemplo, se ainda não existir;
- guarda uma cópia do seu papel de parede atual (`papel-de-parede-original.jpg`), que vira o fundo dos painéis;
- cria na área de trabalho os atalhos **Arrumar área de trabalho** e **Mostrar grade**;
- cria um atalho na pasta Inicializar do Windows, para arrumar a cada login;
- arruma a área de trabalho pela primeira vez.

> O Windows pode bloquear scripts baixados da internet. Os atalhos rodam com `-ExecutionPolicy Bypass`, que libera **só este script, só naquela execução**: não muda nenhuma configuração do Windows. Se o PowerShell reclamar ao rodar à mão, clique com o botão direito no arquivo → *Propriedades* → marque *Desbloquear*.

---

## Uso no dia a dia

| Quero… | Faço |
| --- | --- |
| Arrumar agora (ícone novo, mudei a configuração) | clico em **Arrumar área de trabalho** |
| Ver a grade numerada e o nome dos ícones | clico em **Mostrar grade** (abre também a lista de nomes no Bloco de Notas) |
| Mudar um ícone de seção | copio o nome dele da lista para a seção certa no `secoes.txt` e clico em **Arrumar** |
| Mudar tamanho ou lugar de uma seção | mudo `largura`, `altura`, `coluna` ou `linha` no `secoes.txt` e clico em **Arrumar** |
| Ver o que aconteceu no último login | abro o `organizar-icones.log` |

O script **não fica vigiando** a área de trabalho. Um atalho criado durante o dia aparece onde o Windows puser e vai para a seção no próximo login, ou quando você clicar em **Arrumar**.

---

## Configuração (`secoes.txt`)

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

Para ver os números, clique em **Mostrar grade**. O papel de parede ganha a grade desenhada: números grandes nas bordas e, em cada célula, "coluna, linha" pequeno. Escolha onde quer a seção, anote os números e clique em **Arrumar**, que volta o papel de parede normal.

![Grade numerada no papel de parede](docs/grade-numerada-para-configurar.png)

Se uma seção sair da tela ou ficar em cima de outra, o `organizar-icones.log` avisa com o nome delas.

### Quais ícones entram: `regra`

Uma linha `regra =` para cada ícone ou grupo de ícones:

- Use o **nome do arquivo** do ícone, com a extensão: atalho de programa termina em `.lnk`, jogo da Steam em `.url`, pasta não tem extensão. O **Mostrar grade** abre a lista com o nome exato de todos os ícones, agrupada pela seção onde cada um está hoje.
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

A cada login, pelo atalho na pasta Inicializar. Ele espera a área de trabalho carregar, posiciona os ícones e refaz o papel de parede. E sempre que você clica em **Arrumar área de trabalho**.

### Comandos

```powershell
organizar-icones.ps1                 # arruma agora
organizar-icones.ps1 -Grade          # mostra a grade numerada e a lista de nomes
organizar-icones.ps1 -Instalar       # cria os atalhos, liga na inicialização e arruma
organizar-icones.ps1 -Desinstalar    # tira os atalhos e a inicialização e volta o papel de parede
```

---

## Problemas comuns

**Os ícones voltaram a se embaralhar.** Botão direito na área de trabalho → *Exibir* → veja se "Organizar ícones automaticamente" está ligado. O script desliga ao rodar, mas outro programa ou uma troca de resolução pode religar.

**Mudei a resolução ou a escala da tela.** Cabem mais ou menos ícones. Clique em **Mostrar grade**, ajuste `coluna`, `linha`, `largura` e `altura` e clique em **Arrumar**.

**Um ícone foi para "Outros".** Nenhuma regra casou com o nome dele. Pegue o nome na lista do **Mostrar grade** e ponha numa `regra =` da seção certa.

**Uma seção encheu.** O `organizar-icones.log` lista os ícones que não couberam. Aumente `largura` ou `altura`.

**Troquei o papel de parede pelo Windows e os painéis sumiram.** Eles fazem parte da imagem. Ponha a imagem nova em `papel =` e clique em **Arrumar**.

**Pisca uma janela azul ao clicar no atalho.** É o PowerShell abrindo minimizado; ele fecha sozinho.

**Mais de um monitor.** Não testado: o script considera só o monitor principal.

---

## Desinstalar

```powershell
powershell -ExecutionPolicy Bypass -File C:\organizar-icones\organizar-icones.ps1 -Desinstalar
```

Tira os atalhos e a inicialização e volta o papel de parede original. Os ícones ficam onde estão. Depois é só apagar a pasta.
