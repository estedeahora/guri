# \~!gurí\_<a href="https://github.com/estedeahora/guri"><img src="figures/guri_logo.png" align="right" height="100"/></a>

## Gestor Unificado de formatos para Revistas de Investigación [*Gestor Unificado de formatos para Revistas de Pesquisa*]

<!-- badges: start -->
[![CC BY-NC-SA 4.0](https://img.shields.io/badge/License-CC%20BY--NC--SA%204.0-lightgrey.svg)](http://creativecommons.org/licenses/by-nc-sa/4.0/)
[![es](https://img.shields.io/badge/lang-es-yellow.svg)](https://github.com/estedeahora/guri/blob/main/README.md)
[![en](https://img.shields.io/badge/lang-en-red.svg)](https://github.com/estedeahora/guri/blob/main/README.en.md)
[![Project Status: Active – The project has reached a stable, usable state and is being actively developed.](https://www.repostatus.org/badges/latest/active.svg)](https://www.repostatus.org/#active)
[![R-CMD-check](https://github.com/estedeahora/guri/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/estedeahora/guri/actions/workflows/R-CMD-check.yaml)
[![r-universe](https://estedeahora.r-universe.dev/badges/guri)](https://estedeahora.r-universe.dev/guri)
<!-- badges: end -->

`~!gurí_` é uma proposta que facilita a etapa de produção editorial de revistas científicas, por meio da geração de documentos finais a partir de manuscritos obtidos na etapa de revisão por pares em formato `docx`. Para isso, o projeto baseia-se no pacote R `{guri}`, responsável por coordenar o processo de geração dos documentos finais em diferentes formatos.

Esta proposta busca resolver as dificuldades enfrentadas por revistas acadêmicas de acesso aberto diamante para gerar documentos finais em múltiplos formatos de forma consistente, evitando processos duplicados e altos custos editoriais. Além disso, leva em consideração que muitas revistas científicas utilizam documentos `docx` como base de seus fluxos de trabalho.

A proposta organiza e separa os principais elementos que compõem um artigo científico. Para cada artigo, deve-se preparar um arquivo `docx` (formatado com um modelo predefinido e com as citações identificadas com Zotero) e um arquivo `yaml` com os metadados do artigo. Opcionalmente, podem ser fornecidas versões traduzidas (`artXXX_LL.docx`), arquivos com informações da [taxonomia CRediT](https://credit.niso.org/), elementos flutuantes (figuras e tabelas) e apêndices. A partir desses arquivos iniciais gera-se um arquivo intermediário em `markdown`, utilizado para produzir os documentos finais (em formato `pdf`, `html` e `xml` JATS 1.3). Além disso, por meio de `guri_batch()`, a ferramenta permite montar lotes para depósito de DOI na Crossref, SciELO (SPS 1.9) e Redalyc. Por seu desenho, permite ampla adaptação e personalização para atender às particularidades e à identidade visual de cada revista.

![Esquema geral](figures/scheme_gral.png)

De forma resumida, a proposta do `~!gurí_` compõe-se de dois aspectos que trabalham de maneira coordenada: um fluxo de trabalho e um conjunto de ferramentas de programação. Por um lado, exige adotar um *fluxo de trabalho*, que inclui uma organização específica de arquivos e pastas, bem como a marcação dos manuscritos segundo regras predefinidas. Por outro, baseia-se em um conjunto de *ferramentas de programação* que cuidam da geração dos documentos finais nos diferentes formatos. Grande parte desse trabalho é feita com [Pandoc](https://pandoc.org/), utilizado internamente para a conversão entre formatos de marcação. Para adaptar o Pandoc às necessidades da editoração acadêmica, empregam-se filtros *Lua* e *templates* personalizados. O [*LaTeX*](https://www.latex-project.org/) é usado para gerar os arquivos em `pdf`. Por fim, a linguagem *R* coordena e integra todo o processo por meio do pacote `{guri}`.

## Documentação

Uma descrição detalhada da proposta e do preparo de arquivos pode ser consultada na [documentação do usuário](https://estedeahora.github.io/guri/pt/).

## Dependências de software

Para utilizar esta ferramenta é necessário ter previamente instalado o [R](https://cran.r-project.org/) (versão 4.1.0 ou superior; recomenda-se 4.3 ou superior), sendo aconselhável utilizar o ambiente [RStudio](https://posit.co/products/open-source/rstudio/), que facilita o trabalho com R. Embora outros programas participem do processo, o pacote `{guri}` encarrega-se de instalar essas dependências (veja `guri_install()`). Como parte dessa configuração, o pacote instala o [Pandoc](https://pandoc.org/) (versão exata `3.5`) e uma distribuição *LaTeX* chamada [tinytex](https://yihui.org/tinytex/), com integração direta ao R para instalar os pacotes LaTeX necessários.[^1]

[^1]: Por padrão são instalados pacotes LaTeX utilizados pelo template do Pandoc e pela adaptação da revista, incluindo `amsfonts`, `amsmath`, `lm`, `unicode-math`, `iftex`, `listings`, `fancyvrb`, `booktabs`, `hyperref`, `xcolor`, `soul`, `geometry`, `setspace`, `babel`, `fontspec`, `selnolig`, `mathspec`, `biblatex`, `bibtex`, `upquote`, `microtype`, `csquotes`, `natbib`, `bookmark`, `xurl`, `parskip`, `svg`, `adjustbox`, `fontawesome5`, `caption`, `ccicons`, `relsize`, `truncate`, `lastpage`, `koma-script`, `etoolbox`, `luacolor`, `lua-ul`, `multirow`, `rorlink` e `tabularray`.

## Instalação

Instale o `{guri}` a partir do `r-universe`:

``` r
options(repos = c(
    estedeahora = 'https://estedeahora.r-universe.dev',
    CRAN = 'https://cloud.r-project.org'))
install.packages('guri')
```

Também é possível instalar diretamente do GitHub utilizando `{remotes}` ou `{pak}`:

``` r
# install.packages("remotes")
remotes::install_github("estedeahora/guri")

# ou

# install.packages("pak")
pak::pkg_install("estedeahora/guri")
```

Após instalar o `{guri}`, carregue o pacote e instale as dependências externas (Pandoc e TinyTeX). Esse processo pode levar alguns minutos e requer conexão estável com a internet.

``` r
library(guri)
guri_install()
```

## Licença

*`~!gurí_`* pode ser utilizado como parte do processo de produção de *revistas de acesso aberto diamante* (sem cobrança de taxas de processamento — APC — e sem barreiras de pagamento). Além dessa condição, não há outra restrição além da atribuição de autoria. Solicita-se que, caso sua revista utilize esta ferramenta em seu processo editorial, inclua o seguinte texto em sua página web (habitualmente na seção de política editorial), nos idiomas utilizados pela revista:

> *Español:*\
> Los documentos finales de esta revista fueron generados utilizando [\~!guri\_](https://github.com/estedeahora/guri).
>
> *English:*\
> The final documents of this journal were generated using [\~!guri\_](https://github.com/estedeahora/guri).
>
> *Português:*\
> Os documentos finais desta revista foram gerados usando [\~!guri\_](https://github.com/estedeahora/guri).

Esta ferramenta é distribuída sob licença [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License](http://creativecommons.org/licenses/by-nc-sa/4.0/). Este software não oferece garantias de qualquer tipo.

[![CC BY-NC-SA 4.0](https://licensebuttons.net/l/by-nc-sa/4.0/88x31.png)](http://creativecommons.org/licenses/by-nc-sa/4.0/)

## Contribuir

Contribuições (*pull requests*), relatos de erros e sugestões de melhorias são bem-vindos. Utilize a seção de [issues](https://github.com/estedeahora/guri/issues) para reportar problemas ou propor novas funcionalidades.

## Próximas melhorias (roadmap)

1. [ ] Atualizar a versão do Pandoc e adaptar os templates (`1.2.0`).
2. [ ] Integrar com o OJS por meio de API-REST (download e upload de metadados e composições finais).
3. [ ] Oferecer saída JATS Publishing DTD 1.4 como opção.
4. [ ] Completar o suporte a `tabularray` e atualizar o modelo Word de produção.
5. [ ] Redesenhar o tratamento de elementos flutuantes com divs aninhados em Markdown.
6. [ ] Adicionar formato de saída EPUB (`ebook`).
7. [ ] Desenvolver aplicação web para facilitar a geração de arquivos YAML.
8. [ ] Aprimorar a identificação de mensagens no console e ampliar a suíte de testes.
