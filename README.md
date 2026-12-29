# MegaSampleDK

Compilador + driver para tocar **8 amostras ao mesmo tempo** no Mega Drive e ainda sobrar console para o jogo.

Este repositório começa com uma **prova que funciona**: uma ROM que toca as 8 vozes de amostra da música *Oito Vozes*, de 2:15, gastando
cerca de **10% do 68000**. Falta transformar isso em driver de jogo (FM, PSG, efeitos). O caminho está no fim.

## A ideia em uma frase

O compilador deixa cada som pronto (taxa, nota e volume), de um jeito que o 68000 consegue **somar 4 amostras com uma
instrução só**. O Z80 fica com o que ele faz bem: entregar o som ao DAC na hora certa, sem nunca ler a ROM.

## Por que os drivers atuais param em 3 vozes

O DAC do YM2612 é um só: para tocar várias amostras, alguém tem que somar. No XGM2 e no MDSDRV quem soma é o Z80, e os dois vão
até 3 vozes a ~13,3 kHz. Nessa taxa o Z80 tem ~269 ciclos por amostra, e boa parte vai só para ler a ROM, saturar e escrever no DAC.

## Como funciona

### 1. O compilador faz tudo o que dá para fazer antes

Cada combinação de *(amostra, nota, volume, voz)* que a música usa vira uma **variante** pronta:

- na taxa final (13.317 Hz), já na nota certa e no volume certo;
- em 8 bits **sem sinal**, com um deslocamento fixo por voz;
- cortada no maior tempo que ela chega a tocar, em blocos de 224 amostras.

No console não existe mais conta de volume, de nota nem de saturação. Vibrato, slide e filtro também vão gravados na variante.

### 2. A soma empacotada

Um registrador de 32 bits guarda 4 amostras. `add.l (a1)+,d0` soma as 4 de uma vez, em 14 ciclos:

```
move.l (a0)+,d0     | voz 1: 4 amostras
add.l  (a1)+,d0     | voz 2
add.l  (a2)+,d0     | voz 3
add.l  (a3)+,d0     | voz 4
move.l d0,(buf).w
```

Isso só dá certo se nenhum byte passar de 255, senão o "vai um" suja a amostra vizinha. Quem garante é o compilador: ele toca a
música inteira por dentro, acha o volume geral máximo e escolhe o deslocamento de cada voz para a soma ficar **sempre entre 0 e
255**. Por isso as amostras não podem ter sinal: um número negativo sempre geraria "vai um".

São duas passadas de 4 vozes, porque não há registradores de endereço para 8 fontes e um destino.

### 3. A entrega ao Z80

O 68000 monta o bloco na RAM dele e copia para a RAM do Z80 com `movep.l`, que grava 4 bytes pulando de 2 em 2. Os blocos ficam
intercalados dois a dois: um nos endereços pares, outro nos ímpares.

O Z80 fica parado só ~32 bytes por vez, cerca de meia amostra. O ritmo vem do **Timer A** do YM2612 (53.267 / 4 = 13.317 Hz), então
uma parada curta treme uma amostra e não atrasa a música.

**Consequência boa:** o Z80 nunca lê a ROM. Some o problema clássico de ele disputar o barramento com o DMA de vídeo.

### 4. O tempo

Um bloco = 224 amostras = 16,8 ms, um pouco mais que um quadro NTSC. Uma chamada por quadro mantém 4 blocos de reserva.
O som sai com ~50 a 65 ms de atraso.

## O que foi medido

Música de teste: 135,6 s, 8 vozes, 55 amostras, 7 ou 8 vozes soando juntas em 30% do tempo.

| | |
|---|---|
| Soma de 8 vozes + cópia (só as contas) | 10.636 ciclos por quadro, **8,3%** do 68000 |
| Tudo: notas, soma, cópia e espera do barramento | **9,5 a 10,3%** do quadro |
| Bytes no DAC iguais aos previstos | **1.996.435 de 1.996.435** |
| Pausas maiores que 2 amostras | nenhuma |
| Tremor do ritmo | desvio de 11,5% de uma amostra |
| Sons na ROM | 945 KB (207 variantes) + 10,6 KB de notas |
| Sinal/ruído da soma | 29 dB (misturando antes, em 8 bits: 39 dB) |

A primeira linha foi contada no Musashi. As outras, no Genesis Plus GX. **Ainda não foi testado em console de verdade.**

## As alternativas, comparadas na mesma música

| Caminho | ROM | 68000 | Quando usar |
|---|---|---|---|
| **Soma empacotada (este)** | 945 KB; cresce com os *sons* | ~10% | música longa, ou várias músicas com os mesmos sons |
| Misturar tudo antes, 8 bits | 1.746 KB; cresce com o *tempo* (13 KB/s) | ~0% | vinheta, abertura |
| Misturar tudo antes, 4 bits (ADPCM) | ~873 KB (6,5 KB/s) | ~0% | música curta em loop; o XGM2 já toca isso hoje |
| Somar as 8 no Z80 | menor | ~0% | não cabe a 13 kHz |

Misturar antes e **reaproveitar trechos repetidos** foi a primeira ideia, e nesta música não funcionou: de 336 trechos de 0,4 s,
324 eram diferentes. Basta uma voz mudar para o trecho inteiro ser outro. Pode valer em músicas bem mais repetitivas.

## Rodar

```
sh compilar.sh      # gera saida/megasampledk.bin
```

Precisa de Python 3 (numpy, scipy), `z80asm` e `binutils-m68k-linux-gnu`. A faixa verde no alto da tela é o tempo do 68000 gasto
com som.

| Arquivo | O que é |
|---|---|
| `ferramentas/compilador.py` | música + amostras → `dados.bin` |
| `driver/rom.s` | ROM de teste; a parte do driver é a rotina `som` |
| `driver/z80.asm` | programa do Z80 |
| `exemplo/` | a música (só as 8 vozes de amostra) e os sons |
| `teste/` | compara cada byte que chegou no DAC com o previsto |

Formato de `musica.txt`: `SMP id arquivo taxa ...` (8 bits com sinal), `AMI id nome amostra`, `LEN linhas padrões`,
`N canal padrão linha nota instrumento volume` (canais 6 a 13; nota 108 = taxa original, −1 = para; volume 0–127 nos quatro
primeiros e 0–15 nos outros).

## O que falta para virar driver de jogo

Na ordem. Cada etapa só fecha com o teste dela passando.

1. **Testar no console.** Rodar a ROM num Mega Drive com flashcart e gravar o som.
   *Pronto quando:* toca igual ao emulador, sem chiado novo.
2. **DMA junto.** Fazer DMA de 7 KB por quadro. O 68000 fica parado no DMA, então `som` precisa rodar fora dele.
   *Pronto quando:* os bytes no DAC continuam idênticos.
3. **FM.** Só o Z80 pode escrever no YM2612, porque ele deixa o registrador do DAC selecionado. O 68000 põe pares
   (registrador, valor) numa fila na RAM do Z80, na mesma parada em que copia o som. O Z80 usa ~135 dos 269 ciclos por amostra, e
   sobra tempo para uma escrita por amostra, voltando depois ao registrador 2Ah.
   *Pronto quando:* 5 canais de FM tocam junto e o tremor do ritmo não aumenta.
4. **PSG.** O 68000 escreve direto em `C00011`. O PSG fica **livre**: as 8 vozes saem todas pelo DAC.
5. **Efeitos do jogo.** Reservar uma ou duas vozes. O compilador trata cada efeito como uma variante e separa a faixa dela na conta
   de 0 a 255. Assim qualquer efeito pode entrar a qualquer hora sem estourar.
   *Pronto quando:* disparar todos os efeitos em qualquer ponto nunca passa de 255.
6. **Biblioteca para SGDK.** `MSDK_init`, `MSDK_play`, `MSDK_stop`, `MSDK_sfx`, `MSDK_frame` (uma vez por quadro).
7. **Entrada de VGM / XGM / Furnace.** Ler as amostras dos fluxos de DAC e de PSG e montar as 8 vozes.
8. **Economia de ROM.** Escolher em que voz cada nota toca para repetir menos variantes; usar a mesma variante em várias músicas; meia
   taxa para graves; juntar antes duas vozes que sempre tocam juntas.
9. **Qualidade.** Distribuir melhor o erro de arredondamento das variantes, que é o que separa os 29 dB dos 39 dB.
10. **PAL.** São 50 quadros por segundo: precisa de blocos maiores ou de duas chamadas em alguns quadros.

### Regras que não podem quebrar

- A soma dos 8 deslocamentos é constante. Uma voz parada lê o **silêncio dela** (o próprio deslocamento), nunca zero.
- Toda variante começa em endereço par e tem tamanho múltiplo de 224.
- O compilador **falha** se a soma sair de 0..255. Nunca deixar isso para o console resolver.
- Parar o Z80 por menos de uma amostra de cada vez.
- Depois de mexer no driver, rodar `teste/confere.py`: tem que dar 100%.

### Conta para mais vozes (calculado, não testado)

Cada voz a mais custa 784 ciclos por quadro, 0,6% do 68000. Com 16 vozes a soma ficaria perto de 15%. O limite passa a ser o
volume de cada voz, porque todas dividem a mesma faixa de 0 a 255.

## Teste

O teste usa o Genesis Plus GX (libretro) com `teste/registro-do-dac.patch`, que grava cada escrita no YM2612, e `teste/roda.c`, que
abre a ROM sem janela. Depois: `python3 teste/confere.py registro.log saida/soma.npy`. O patch e o `roda.c` seguem a licença do
emulador e servem só para testar; o driver não usa nada dele.

## Créditos

Projeto de Luciano Niemann ([LucNiemann](https://github.com/LucNiemann), Registro Gamer) e Daniel ([bollux78](https://github.com/bollux78)). Consultados para entender o que já existe, sem copiar código:
[SGDK / XGM2](https://github.com/Stephane-D/SGDK), de Stephane Dallongeville;
[MDSDRV](https://github.com/superctr/MDSDRV), de superctr;
[Mega PCM 2](https://github.com/vladikcomper/MegaPCM), de Vladikcomper.

## Licença

[MIT](LICENSE): pode usar em qualquer jogo, inclusive vendido, mantendo o aviso de direitos autorais. A exceção são os dois arquivos do
emulador em `teste/`, como explicado em "Teste".
