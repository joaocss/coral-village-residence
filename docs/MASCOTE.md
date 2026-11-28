# Mascote do Coral Assist — especificação e prompt

Guia para gerar o mascote **próprio** do assistente do portal e instalá-lo no site.
Nasce do condomínio: paleta, símbolo e tom são os da marca Coral Village, então ele
pode ser usado sem depender de imagem de terceiros.

## Onde ele aparece

| Lugar | Arquivo que o build procura |
|---|---|
| Avatar do widget flutuante (todas as páginas) | `imagens/coral-assist-mascote.png` |
| Topo da página `coral-assist.html` | o mesmo arquivo |

`build.mascote()` usa o `.webp` quando existe e cai no `.png`; sem nenhum dos dois,
volta ao ícone de chat atual — não quebra o layout enquanto o arquivo não chega.

## Identidade a respeitar

| Cor | Hex | Uso no mascote |
|---|---|---|
| Coral | `#E8604C` | asas, topete e cauda — a cor que identifica a marca |
| Coral forte | `#C4452F` | sombras e dobras dentro das áreas coral |
| Turquesa | `#17706F` | um único detalhe de acento (olhos ou lencinho) |
| Areia | `#F7F1EA` | corpo/barriga |
| Branco quente | `#FFFCF9` | luz alta no peito |

O símbolo da marca é uma **espiral de coral estilizada**, monocromática em `#E8604C`
(ver `logo-simbolo.svg`). Ela entra **discretamente em relevo no peito** do mascote —
é o que amarra o personagem ao condomínio.

Tom: acolhedor e prestativo, nada infantilizado. Ele atende morador adulto sobre
regimento, taxa e reserva de área.

## Prompt (inglês — a maioria dos geradores responde melhor)

```
3D character render of a small, friendly round bird mascot, soft matte clay /
vinyl-toy finish, chubby proportions, large glossy dark eyes, small warm-orange
beak, gentle welcoming smile.

Body and belly in warm sand white (#F7F1EA to #FFFCF9). Wings, head crest and
tail feathers in coral orange (#E8604C), with deeper coral (#C4452F) in the
shadows and feather folds. One single teal accent (#17706F) as a small detail.

On its chest, a subtly embossed stylized coral spiral emblem in the same coral
tone, low relief, like a soft debossed logo — understated, not a printed sticker.

Pose: three-quarter front view, floating slightly, both wings open in a small
welcoming gesture, looking straight at the viewer.

Soft warm studio lighting, gentle rim light, smooth subsurface-like shading,
very soft contact shadow under the body.

Transparent background. Square 1:1 composition, character centered with about
10% margin on all sides. Clean, modern, premium brand-mascot quality.
```

### Prompt em português (se o gerador for PT-BR)

```
Render 3D de um mascote passarinho pequeno e simpático, acabamento fosco de
argila/brinquedo de vinil, corpo roliço, olhos grandes escuros e brilhantes,
bico pequeno alaranjado, sorriso acolhedor.

Corpo e barriga em branco areia (#F7F1EA a #FFFCF9). Asas, topete e cauda em
laranja coral (#E8604C), com coral escuro (#C4452F) nas sombras e dobras. Um
único detalhe em turquesa (#17706F) como acento.

No peito, o emblema de uma espiral de coral estilizada em baixo-relevo, no mesmo
tom coral, discreto — como uma marca gravada, não um adesivo.

Pose: três quartos de frente, levemente flutuando, asas abertas num gesto de
boas-vindas, olhando para quem vê.

Iluminação de estúdio suave e quente, luz de contorno leve, sombra de contato
suave sob o corpo. Fundo transparente. Composição quadrada 1:1, personagem
centralizado com cerca de 10% de margem. Qualidade de mascote de marca.
```

### Prompt negativo

```
text, letters, watermark, signature, logo of another brand, photorealistic
feathers, human face, human hands, busy background, gradient background box,
harsh shadows, neon colors, blue or purple tones, cluttered props, multiple
characters
```

## Variações que valem gerar

1. **Base (a principal)** — corpo inteiro, asas abertas, como no prompt acima. É a que vira `coral-assist-mascote.png`.
2. **Close do rosto** — mesmo personagem, enquadramento do peito para cima. Fica melhor no avatar pequeno de 38px do widget, onde o corpo inteiro some.
3. **Aceno** — uma asa levantada acenando, para a mensagem de boas-vindas do chat.

Gere a 1 primeiro. Com ela aprovada, peça as outras **no mesmo chat do gerador**,
pedindo "mesmo personagem, mesma paleta e acabamento, apenas outra pose" — é o que
mantém a consistência.

## Saída técnica

- **PNG com fundo transparente**, 1024×1024.
- Se o gerador não fizer transparência, peça **fundo chapado em `#F7F1EA`** e me mande assim: eu recorto o fundo e gero o PNG transparente.
- Nada de texto na imagem.

## Como instalar

1. Salve como `imagens/coral-assist-mascote.png` (nome exato).
2. `python build.py`
3. commit + push — o Cloudflare Workers Builds publica em 1–2 min.

Ou me mande o arquivo aqui que eu faço o recorte, gero a versão `.webp` (bem mais
leve para o avatar) e deixo commitado.

## Por que não usar o passarinho do print

O mascote da referência é a assistente de **outro aplicativo**. Usá-lo como rosto
oficial do Coral Assist expõe o condomínio a questionamento de direito de imagem
depois — e num portal que já carrega convenção, regimento e dado de morador, não
compensa. O personagem desta especificação guarda o que era bom na referência (3D
macio, redondo, acolhedor, coral) sendo do condomínio.
