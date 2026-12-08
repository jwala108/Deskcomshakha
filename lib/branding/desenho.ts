/**
 * O DESENHO da marca do produto — símbolo e logotipo — como geometria pura.
 *
 * Mora aqui, e não num `.svg` em `public/`, por duas razões que a doutrina de
 * marca própria já paga:
 *
 *  1. `public/` é servido a todo mundo, sempre. Um arquivo fixo ali seria a
 *     marca do PRODUTO na instalação de um revendedor que configurou a dele —
 *     é exatamente o vazamento que `tests/unit/branding.test.ts` vigia. Como
 *     geometria, o desenho só aparece onde um componente decide que a marca em
 *     vigor é a padrão (`marcaEhADoProduto`, em `lib/branding.ts`).
 *  2. O favicon (`app/icon.tsx`) é gerado em runtime pelo `ImageResponse`, que
 *     aceita SVG inline mas não lê arquivo do disco. Um único desenho alimenta
 *     a tela e o ícone — dois arquivos divergiriam na primeira revisão da marca.
 *
 * As cores NÃO estão aqui de propósito: quem desenha escolhe (a tela lê os
 * tokens do tema; o favicon lê a régua do produto). A fonte deste arquivo são
 * os SVGs em `docs/brand/`; ao trocar a arte, regenere os dois lados a partir
 * deles.
 */

/** Glifo com a transformação que o posiciona no `viewBox` do logotipo. */
export type Glifo = { readonly transform: string; readonly d: string };

const D_ABERTO =
  "M26 108V43c0-10 8-18 18-18h54c56 0 91 33 91 81s-35 81-91 81H45l34-34h19c35 0 56-17 56-47s-21-47-56-47H60v49Z";

/** O símbolo: um D aberto com um módulo quadrado destacado. Quadrado de 216. */
export const SIMBOLO = {
  viewBox: "0 0 216 216",
  transform: "translate(0.5 2)",
  d: D_ABERTO,
  modulo: { x: 26, y: 125, width: 34, height: 34, rx: 4 },
} as const;

/**
 * O logotipo: símbolo + "Nexelay", com o texto já convertido em
 * caminhos — não depende de fonte instalada nem de `@font-face`.
 *
 * As letras de "Nexelay" vêm de uma fonte geométrica (Segoe UI
 * Semibold) convertida em `d` — mesmo texto, sem depender de `@font-face`
 * em runtime. O símbolo segue sendo o D aberto de `SIMBOLO`.
 * O "CRM" saiu do nome do produto ("Nexelay", sem sufixo): a geometria do
 * sufixo sumiu, e a cor de sufixo continua na paleta por ser a regra do
 * teste de paridade (`CLASSES_DE_COR` × `CORES_DA_MARCA`), mesmo vazia.
 */
export const LOGOTIPO = {
  viewBox: "0 0 536 156",
  /** Proporção largura/altura do `viewBox`, para dimensionar por altura. */
  proporcao: 536 / 156,
  simbolo: { transform: "translate(12 12) scale(0.6111)", d: D_ABERTO, modulo: SIMBOLO.modulo },
  nome: [
    {
      transform: "translate(164 112)",
      d: "M68.16-67.22L68.16 0L52.88 0L25.17-42.23Q22.73-45.94 21.80-47.81L21.80-47.81L21.61-47.81Q21.98-44.25 21.98-36.94L21.98-36.94L21.98 0L7.69 0L7.69-67.22L24-67.22L50.67-26.30Q52.50-23.53 54.05-20.81L54.05-20.81L54.23-20.81Q53.86-23.16 53.86-30.05L53.86-30.05L53.86-67.22L68.16-67.22ZM125.20-26.02L125.20-19.78L93.89-19.78Q94.64-9.33 107.06-9.33L107.06-9.33Q114.98-9.33 120.98-13.08L120.98-13.08L120.98-2.39Q114.33 1.17 103.69 1.17L103.69 1.17Q92.06 1.17 85.64-5.27Q79.22-11.72 79.22-23.25L79.22-23.25Q79.22-35.20 86.16-42.19Q93.09-49.17 103.22-49.17L103.22-49.17Q113.72-49.17 119.46-42.94Q125.20-36.70 125.20-26.02L125.20-26.02ZM93.80-28.88L111.47-28.88Q111.47-39.19 103.13-39.19L103.13-39.19Q99.56-39.19 96.96-36.23Q94.36-33.28 93.80-28.88L93.80-28.88ZM164.25-48L180.38-48L164.53-24.75L180.28 0L163.22 0L156.28-12.94Q155.44-14.48 154.27-17.30L154.27-17.30L154.08-17.30Q153.38-15.33 152.16-13.08L152.16-13.08L145.17 0L128.16 0L144.38-23.91L129.14-48L146.30-48L153.14-34.55Q154.50-31.88 155.06-30.05L155.06-30.05L155.25-30.05Q156-32.25 157.27-34.64L157.27-34.64L164.25-48ZM230.16-26.02L230.16-19.78L198.84-19.78Q199.59-9.33 212.02-9.33L212.02-9.33Q219.94-9.33 225.94-13.08L225.94-13.08L225.94-2.39Q219.28 1.17 208.64 1.17L208.64 1.17Q197.02 1.17 190.59-5.27Q184.17-11.72 184.17-23.25L184.17-23.25Q184.17-35.20 191.11-42.19Q198.05-49.17 208.17-49.17L208.17-49.17Q218.67-49.17 224.41-42.94Q230.16-36.70 230.16-26.02L230.16-26.02ZM198.75-28.88L216.42-28.88Q216.42-39.19 208.08-39.19L208.08-39.19Q204.52-39.19 201.91-36.23Q199.31-33.28 198.75-28.88L198.75-28.88ZM253.78-71.06L253.78 0L238.97 0L238.97-71.06L253.78-71.06ZM306.19-28.69L306.19 0L292.17 0L292.17-6.89L291.98-6.89Q287.16 1.17 277.69 1.17L277.69 1.17Q270.70 1.17 266.70-2.79Q262.69-6.75 262.69-13.36L262.69-13.36Q262.69-27.33 279.23-29.48L279.23-29.48L292.27-31.22Q292.27-39.09 283.73-39.09L283.73-39.09Q275.16-39.09 267.42-33.98L267.42-33.98L267.42-45.14Q270.52-46.73 275.88-47.95Q281.25-49.17 285.66-49.17L285.66-49.17Q306.19-49.17 306.19-28.69L306.19-28.69ZM292.27-19.50L292.27-19.50L292.27-22.73L283.55-21.61Q276.33-20.67 276.33-15.09L276.33-15.09Q276.33-12.56 278.09-10.95Q279.84-9.33 282.84-9.33L282.84-9.33Q287.02-9.33 289.64-12.21Q292.27-15.09 292.27-19.50ZM348.94-48L363.61-48L344.11 3.84Q337.08 22.55 322.92 22.55L322.92 22.55Q317.53 22.55 314.06 21.33L314.06 21.33L314.06 9.52Q317.02 11.25 320.48 11.25L320.48 11.25Q326.20 11.25 328.45 5.86L328.45 5.86L330.98-0.09L311.48-48L327.89-48L336.84-18.80Q337.69-16.08 338.16-12.38L338.16-12.38L338.34-12.38Q338.77-15.09 339.89-18.70L339.89-18.70L348.94-48Z",
    },
  ] as readonly Glifo[],
  /** Vazio: o sufixo "CRM" saiu do nome ("Nexelay"). O grupo de cor segue
   *  declarado — `CLASSES_DE_COR` e `CORES_DA_MARCA` casam por paridade. */
  sufixo: [] as readonly Glifo[],
} as const;

/**
 * As cores da marca do produto, por tema — os mesmos graus da régua
 * (`regua-do-produto.ts`): sálvia 600/400 para o símbolo, neutro 900/0 para
 * o nome e neutro 600/300 para o "CRM". Copiadas dos SVGs de `docs/brand/`.
 */
export const CORES_DA_MARCA = {
  claro: { simbolo: "#506d48", nome: "#1c1a16", sufixo: "#5d594f" },
  escuro: { simbolo: "#82a077", nome: "#f5f4ef", sufixo: "#8e8b7f" },
} as const;
