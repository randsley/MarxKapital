# Registo de alterações

*[🇬🇧 Read this in English](CHANGELOG.md)*

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.21705369.svg)](https://doi.org/10.5281/zenodo.21705369)

Formato baseado em Keep a Changelog. Versionamento semântico.

## [1.3.0] — 2026-12-07

DOI desta versão (Zenodo): [10.5281/zenodo.24985241](https://doi.org/10.5281/zenodo.24985241). Para citar todas as versões, use o DOI conceptual acima.

### Adicionado
- `international_labor_values` (`src/value_transfers.jl`): valores-trabalho
  de um sistema input-output entre países, `λ(I − A) = l`, com as horas de
  cada país de origem incorporadas numa unidade de produção, a parte
  estrangeira do trabalho e o conteúdo em inputs de fora do sistema. A
  extração estática `data/figaro_labor_values.csv` (com
  `data/figaro_embodied_hours.csv`; `data/build_figaro_labor_values.jl`)
  aplica-a ao quadro completo da UE do FIGARO, 27 países × 23 grupos de
  ramos, 2010–2024, ao lado dos valores-trabalho domésticos do mesmo
  quadro. O quadro em bruto fica em cache fora do repositório; só os
  resultados derivados são incluídos. Os grupos de ramos passam para
  `data/figaro_groups.jl`, partilhado com `data/build_figaro_domestic.jl`.
  `international_transfers` dá a cada país-ramo o seu subsistema
  verticalmente integrado através das fronteiras e a transferência
  `T = lucro − s`, com as horas valorizadas à MELT do país onde são
  trabalhadas ou a uma MELT única para todo o sistema; a extração traz as
  duas, para o sistema da UE e para os domésticos.
- Notebook 19, o trabalho incorporado na UE e no mundo: valores-trabalho
  com as cadeias de abastecimento da UE e do mundo e transferências a
  MELTs nacionais, à MELT da UE e à MELT mundial.
- `data/figaro_world_labor_values.csv` e
  `data/figaro_world_embodied_hours.csv` (`data/build_figaro_world_labor_values.jl`):
  o mesmo sobre o quadro completo do FIGARO, 50 áreas, 2010–2022, com o
  emprego da base Trade in Employment da OCDE (em cache fora do
  repositório; a API da OCDE pode exigir que o ficheiro seja guardado a
  partir de um navegador) e as estimativas modeladas da OIT, e as horas
  por pessoa da OIT. O código de leitura do FIGARO passa para
  `data/figaro_common.jl`.
- `data/world_price_levels.csv` (`data/build_world_price_levels.jl`): o
  nível de preços de cada área do quadro mundial do FIGARO, PIB do Banco
  Mundial a taxas de mercado sobre o PIB em PPC, com o resto do mundo como
  resíduo. O extrato mundial ganha cada subsistema em PPC (`W_sub_ppp`,
  `profit_sub_ppp`, `s_common_ppp`), e o notebook 19 e o documento de
  trabalho apresentam também a MELT mundial em PPC.
- `src/firm_rents.jl`: o teste do tecno-feudalismo nas empresas.
  `compute_firm_rents` (renda face à taxa média do ano sobre o capital
  operacional, o capital tangível ou o capital com a I&D capitalizada por
  `rd_stock`; investimento líquido), `firm_group_rents`,
  `firm_long_run_rents` (a persistência dos lucros de Mueller, empresa a
  empresa) e os grupos `BIG_FIVE`/`OTHER_PLATFORMS`. `data/sec_firms.csv`
  e `data/sec_firm_names.csv` (`data/build_sec_firms.jl`) a partir dos
  dados XBRL da SEC, empresas cotadas nos EUA 2009–2024; a SEC pede um
  contacto, lido de `SEC_CONTACT`. Notebook 20, as rendas das empresas.
- Documento de trabalho sobre o debate do tecno-feudalismo
  (`paper/technofeudalism/`). `technofeudalism.jl` corre todas as
  especificações do teste das transferências de valor (lucro líquido ou
  bruto; capital `K`, `K + V` ou tangível; trabalhadores por conta própria
  excluídos ou imputados; finanças incluídas ou não; grupo de plataformas
  principal ou alargado), o teste ao nível da secção com e sem a Irlanda, a
  verificação do investimento, as referências dos subsistemas e de Sraffa e
  o trabalho incorporado além-fronteiras (sistemas da UE e mundial do
  FIGARO), e o teste ao nível das empresas nas contas da SEC (Secção 7,
  `table_firms.tex`). Escreve as macros de `figures/technofeudalism_stats.tex`, as tabelas de
  robustez e das referências, três figuras e `results.csv` (todas as
  especificações, com a data das extrações). `main.tex` lê todos os números
  dessas macros.
- `compute_value_transfers` e `check_value_transfers`
  (`src/value_transfers.jl`): por país, setor e ano, a mais-valia
  produzida (`s = μL − W`, com a MELT da Nova Interpretação
  `μ = ΣVA/ΣL` e as horas trabalhadas diretas) face ao lucro apropriado,
  a transferência `T = Π − s` e a sua divisão na parte explicada pela
  intensidade de capital (`P_transfer = r̄B − s`) e no resíduo
  `rent = Π − r̄B`. Lucro líquido ou bruto, capital `K` ou `K + V`, e os
  trabalhadores por conta própria excluídos ou imputados por pessoa ou por
  hora. `labor = :wage_weighted` pondera as horas pelos salários relativos
  (trabalho complexo reduzido a simples), o que dá uma taxa de mais-valia
  igual, `s = W·ΣΠ/ΣW`; `rent` é igual nos dois casos. `Σ T = 0` e
  `Σ rent = 0` em cada país-ano (testado).
- Valores-trabalho e preços de produção (fase 5 do teste do
  tecnofeudalismo). `data/figaro_domestic.csv`
  (`data/build_figaro_domestic.jl`): os blocos domésticos dos quadros
  input-output FIGARO do Eurostat, 26 países, 2010–2024, somados aos ramos
  do teste. `data/eurostat_eu_assets.csv` (`data/build_eurostat_assets.jl`):
  stocks líquidos de capital por ativo. `io_coefficients` e
  `vertically_integrate` (subsistemas verticalmente integrados, com os
  valores-trabalho `λ`); `capital_by_producer` e `sraffian_transfers`
  (renda face aos preços de produção, com uma matriz de capital
  construída); em `src/analysis.jl`, `compute_production_prices_stock`
  (`p = pA + r·pB + c`) e `uniform_profit_rate`, sem alterar
  `compute_production_prices`. Notebook 18, *Labour values and prices of
  production*: a ordenação das rendas dos ramos quase não muda com
  qualquer das referências (correlações de ordem 0,98 e 0,99); a renda
  mediana das atividades de informática é 14% do capital na referência
  simples, 9% no seu subsistema e 16% aos preços de produção. O
  `docs/LIMITATIONS.pt.md` ganha a secção 13 sobre o âmbito do teste.
- Investimento líquido (`src/value_transfers.jl`):
  `compute_net_investment_ratio` (o agregado de Durand,
  `(GFCF − CFC)/(GDP − CFC)`, a partir do extrato AMECO) e
  `compute_net_investment`/`net_investment_by_country` (investimento
  líquido por secção, dividido entre propriedade intelectual, medida a
  partir do stock de PPI, e ativos tangíveis, com a depreciação de PPI
  implícita como verificação). Notebook 17, *Investment and intangibles*:
  o investimento líquido dos setores mercantis caiu de 4,0% do valor
  acrescentado líquido em 2000–07 para 2,1% em 2015–23, todo ele
  tangível; o investimento líquido em PPI ficou abaixo de um ponto,
  enquanto o bruto subiu de 5% para 7%. As atividades de informática e
  serviços de informação investem mais do que antes e, entre ramos, renda
  e investimento líquido não estão relacionados.
- Intangíveis: `compute_value_transfers(...; capital = :K_tangible)` mede
  a renda face ao stock líquido de capital sem os produtos de propriedade
  intelectual. `data/eurostat_eu_sectors.csv` ganha as colunas opcionais
  `capital_IPP`, `GFCF_IPP` e os stocks a preços do ano anterior
  `capital_pyr`, `capital_IPP_pyr` (para o investimento líquido em
  volume), e `data/eurostat_eu_a64.csv` as três últimas; as quotas do
  EUKLEMS ganham `share_IPP`, pelo que o stock de propriedade intelectual
  A64 da Alemanha, Espanha e Dinamarca também fica preenchido. Os valores
  existentes não mudam. Os notebooks 15 e 16 apresentam a variante: sem
  intangíveis, a renda das atividades de informática e serviços de
  informação é 47% do capital tangível na mediana, a mais alta dos 17
  ramos, estável desde 2010.
- Corrigido: em `compute_value_transfers` qualquer opção de capital que
  não `:K` somava os salários à base de capital.
- Persistência por grupo (`src/mobility_estimation.jl`):
  `estimate_persistence_by_group` (um `ρ` por grupo numa só regressão de
  efeitos fixos, erros por clusters), `persistence_difference`,
  `half_life`, o jackknife de meio painel `jackknife_persistence` para o
  enviesamento de Nickell (a docstring avisa que corrige em excesso
  quando os níveis das unidades derivam) e o bootstrap por clusters de
  países `bootstrap_persistence`. A secção de persistência do notebook 16
  usa-os: a renda das atividades de informática e serviços de informação
  não é mais persistente do que a de outros ramos (diferença 0,02,
  intervalo bootstrap de −0,12 a +0,09).
- Notebook 16, *Rent at the industry level*: os testes do notebook 15 com
  a secção J dividida em J58-J60, J61 e J62_J63, para os 16 países com
  stocks de capital a esse nível. As atividades de informática e serviços
  de informação obtêm uma renda considerável sobre o capital (mediana de
  12%), as telecomunicações menos do que a média; imputar um salário aos
  trabalhadores por conta própria reduz a mediana para 3%, a renda cai
  desde cerca de 2000 e não é mais persistente do que a de outros ramos.
- `data/eurostat_eu_a64.csv` (`data/build_eurostat_a64.jl`): os ramos A64
  das secções J e C de que o teste das transferências de valor precisa
  (J58-J60, J61, J62_J63, C20), para os 26 países do extrato por secções,
  com as mesmas séries e o stock de capital em produtos de propriedade
  intelectual. O Eurostat publica stocks de capital a este nível para 13
  países; para a Alemanha, Espanha e Dinamarca (até 2021) o stock é a
  quota do ramo na sua secção segundo o EUKLEMS & INTANProd
  (`data/euklems_capital_shares.csv`, `data/build_euklems_shares.jl`) vezes
  o stock da secção do Eurostat, assinalado em `capital_source`.
- `split_sections` (`src/value_transfers.jl`): substitui secções pelos seus
  ramos (ou um ramo e o resto, p. ex. C20 e o resto de C) na sequência
  mais longa de anos completos de cada país, pronta para
  `compute_value_transfers`. O parser do Eurostat
  (`_fetch_eurostat_sections_by_geo`) aceita uma lista opcional de
  `codes` para guardar ramos A64.
- Notebook 15, *Value transfers and rent: a test of techno-feudalism*: a
  decomposição no painel de 26 países ao nível das secções NACE, com as
  duas formas de contar o trabalho, perguntando se a secção J (informação
  e comunicação) obtém uma renda grande, crescente e persistente (Durand)
  ou uma que a concorrência desgasta (Morozov). A este nível não é grande,
  nem crescente, nem invulgarmente persistente.
- `data/eurostat_eu_sectors.csv` ganha duas colunas opcionais, `hours` e
  `hours_employees` (horas trabalhadas pelo emprego total e pelos
  trabalhadores por conta de outrem, `NAMA_10_A64_E`, `THS_HW`), para a
  decomposição das transferências de valor. São publicadas para todas as
  linhas. `data/build_eurostat_sectors.jl` aceita uma pasta de saída
  opcional, para comparar uma reconstrução com o ficheiro versionado
  antes de o substituir.

### Alterado
- O extrato setorial do Eurostat é reconstruído com a edição de 6 de
  dezembro de 2026. O Eurostat reviu os stocks de capital de Itália
  (2010–2023), Hungria (2011–2023), Bélgica (2022–2024) e Países Baixos
  (2024) e o investimento de Chipre e Letónia (2022–2023), e acrescenta
  mais um ano para a Bélgica (2025), a Hungria e a Itália (2024). A
  secção 5.8 do artigo e os notebooks 9–14 são regenerados; as
  estimativas mudam só no último algarismo (p. ex. η 0,15 → 0,14, erro
  padrão igual) e nenhuma conclusão muda. Os números citados no texto
  dos notebooks, em `notebooks/README.md` e em `docs/LIMITATIONS.md` são
  atualizados em conformidade.
- `docs/LIMITATIONS.md` abre com uma tabela-resumo (estado e o que ainda
  está em aberto, por item), cada secção começa com um resumo curto do
  estado atual, e a secção 1 divide-se em subsecções por mecanismo.
- `docs/PROJECT_STATUS.md` é reescrito para a versão 1.2.0: o que o
  modelo faz, os dados, os notebooks e os testes, e o que continua em
  aberto. Tinha parado na versão 0.6.0; a história está neste registo.

## [1.2.0] — 2026-11-13

DOI desta versão (Zenodo): [10.5281/zenodo.24182164](https://doi.org/10.5281/zenodo.24182164). Para citar todas as versões, use o DOI conceptual acima.

### Acrescentado
- `capital_goods` e `benchmark_output` em `simulate_Ndept(_custom)` (com
  `rationing = true`; as predefinições são idênticas bit a bit), que fazem
  o balanço descontado de `net_intermediate` valer com tabelas reais:
  - `capital_goods`: o investimento bruto compra bens de capital em
    parcelas dadas (um vetor, ou uma matriz `N×N` por setor comprador) em
    vez de procurar os inputs circulantes do output em expansão (`A·Δx`).
    `capital_goods_composition(fd; A, min_share)` dá as parcelas a partir
    da formação bruta de capital da IOT ou do seu resíduo de linha.
  - `benchmark_output`: fatores por setor, fixados em `t = 0`, dão ao
    output bruto reconstruído a composição da IOT (`_output_scale`).

  Com a IOT portuguesa o balanço vale então em `t = 0` e fica vinculado à
  medida que a composição setorial deriva, em cerca de 3 anos com o `σ_v`
  calibrado de 0,15 e ao longo de décadas com o estimado ≈ 0,01
  (`docs/LIMITATIONS.pt.md` §1).
- `net_intermediate = true` em `simulate_Ndept(_custom)` (exige
  `coupled = true` e `rationing = true`; as predefinições são idênticas bit
  a bit): o racionamento compara a procura de investimento com a oferta
  líquida da reposição dos inputs intermédios do período,
  `max(x − A·x − φ·x, 0)` (`_investable_supply`). Com a IOT portuguesa a
  acumulação colapsa, porque o resíduo de linha da IOT é a FBCF, produzida
  por poucos setores, enquanto a procura de investimento do modelo tem a
  composição de uma coluna de `A`; `docs/LIMITATIONS.pt.md` §1 explica-o e
  o que continua em aberto (uma matriz de bens de capital).
- Uma forma linear do reinvestimento e uma saída para o capital pouco
  rentável (`simulate_Ndept(_custom)`, tudo opcional; as predefinições ficam
  idênticas bit a bit):
  - `reinvestment_form = :linear` reinveste `σ_c·[(1−η)Π + η·r̄·K]`, com
    `r̄ = ΣΠ/ΣK`. Está definida com prejuízos, pelo que `η` funciona agora
    no sistema cruzado (preços de mercado), onde precisa desta forma. Com
    um `σ_c` comum não altera o reinvestimento agregado.
  - `exit_rate = φ` e `exit_hurdle = h`: os setores cuja taxa de lucro está
    abaixo de `h·r̄` abatem `φ·(h·r̄ − r)·C` de capital constante por ano
    (`_exit_flow`). Com `h = 0` só os setores com prejuízo o fazem.
  - `investment_floor = θ`: o reinvestimento bruto é pelo menos `θ·δ·C`
    (`_investment_floor`), a irreversibilidade que o painel da UE mostra.
    Com preços de mercado, o investimento a mais sai do consumo dos
    capitalistas. `estimate_investment_floor` estima `θ` a partir dos anos
    com prejuízo (`compute_investment_panel` ganha a taxa de depreciação
    `dk`).
  - Todas funcionam com os jacobianos, `balanced_growth`,
    `with_parameter` (`:exit_rate`, `:exit_hurdle`, `:investment_floor`) e
    `parameter_jacobian`.
- `estimate_investment_function(...; form = :linear, exit_hurdle)`: a forma
  linear no painel da UE, incluindo os anos com prejuízo que a forma de
  potência deixa de fora. É linear em `(λ(1−η), λη)`, pelo que também
  estima `η` livremente (`unrestricted`, com erros pelo método delta).
  `exit_hurdle` acrescenta o regressor da saída. `compute_investment_panel`
  ganha `kv`, `rbar_K` e `valid_linear`, e `estimate_fe_ols` devolve a
  matriz de covariância por clusters (`V_cluster`).
- Opções de calibração para o piso de `e` (`calibrate_portugal_model`,
  todas opcionais; as predefinições não mudam):
  - `sectors = :market` deixa de fora o imobiliário e os serviços não
    mercantis (L, O, P, Q, `NON_MARKET_SECTIONS`). O que os setores
    mercantis lhes compram é tratado como importação, e o que eles compram
    aos setores mercantis passa a procura pública.
  - `e_years` calcula `e` sobre vários anos.
  - `e_floor` fixa o piso (0,1 por omissão).
  - `self_employed = :imputed_hours` imputa o rendimento do trabalho dos
    independentes por hora trabalhada (`fetch_eurostat_sector_hours`).

  Para Portugal em 2022 o piso aplica-se a 1 de 15 setores mercantis (a
  eletricidade, atingida pela crise energética) em vez de 4 de 19.
- `docs/NATIONAL_ACCOUNTS.pt.md` (e `.md`), com ligação no README: que
  rubrica do SEC 2010 e que série do Eurostat dão cada grandeza do modelo,
  como é tratada cada secção NACE (mercantil ou não mercantil; a distinção
  entre trabalho produtivo e improdutivo que o modelo não faz), como se
  contam os independentes, e o que faz o piso de `e`.
- Notebook 14, `14_variable_capital_mobility_and_tssi_dynamics`: `μ_v`
  estimado no painel da UE (0,037, erro 0,016, na massa salarial; 0,024,
  erro 0,009, no emprego), contra um ponto de Hopf em `μ_v` ≈ 1,22 na
  economia cruzada calibrada de Portugal, 33 vezes mais alto, pelo que os
  ciclos de acumulação ficam fora do intervalo empírico; e a mesma economia
  com dinâmica conduzida pela TSSI, cujo crescimento equilibrado,
  estabilidade e resposta a um choque de preço são quase os de preços
  correntes.
- Dinâmica conduzida pela TSSI, `tssi_dynamics = true` com desfasamento
  `τ` (`simulate_Ndept(_custom)`, nos dois sistemas acoplados; opcional, os
  valores por omissão dão resultados idênticos bit a bit): a taxa de lucro
  que conduz a mobilidade, o reinvestimento, o piso e a saída é calculada
  sobre o capital adiantado a custo histórico, com o valor contabilístico
  do capital fixo acrescentado ao estado (`src/tssi.jl`:
  `_book_value_flow`, `_tssi_price_flow`, `_tssi_initial`). Os bens de
  capital são comprados a preços de mercado no sistema cruzado e a preços
  temporais TSSI, que seguem o mapa TSSI com um desfasamento contínuo, no
  acoplado. `balanced_growth`, os jacobianos e `with_parameter(:tssi_τ)`
  funcionam com ela.
- Estimação da mobilidade do capital variável `μ_v`
  (`src/mobility_estimation.jl`): `compute_labor_panel` constrói o painel
  da equação do modelo `dV/dt = σ_v·S + μ_v·(r − r̄_V)·V` (crescimento da
  massa salarial ou do emprego, o `S/V` do ano anterior, e o diferencial
  face à taxa de lucro média ponderada por V, que soma zero), e
  `estimate_variable_mobility` estima `σ_v` e `μ_v` com efeitos fixos e
  erros agrupados ou de Driscoll–Kraay.
- O inventário perpétuo por tipo de ativo, `perpetual_inventory = :by_asset`
  (`calibrate_portugal_model`, `calibrate_with_ameco_v2`; `true` passa a
  ser também `:single`). A taxa de depreciação de cada tipo de ativo
  tira-se da FBCF e do stock líquido por ativo do Eurostat em volumes
  encadeados (`estimate_asset_depreciation`, `asset_depreciation_rates`),
  a recursão corre em volumes e cada ativo é reavaliado pelo seu próprio
  deflator da FBCF (`compute_pim_capital_stock_by_asset`, com
  `fetch_eurostat_sector_gfcf_by_asset_series` e
  `fetch_eurostat_sector_capital_stock_by_asset_series`). Em Portugal o
  desvio face ao stock reportado passa de −28,2% para −1,9% em 2022 (de
  −15,4% para −3,3% em 2010).
- Site: a página inicial (nas duas línguas) tem um bloco "Resultados
  empíricos" com gráficos dos notebooks 10, 11 e 13 (mobilidade do capital
  e reinvestimento), tirados dos notebooks executados por `build_site.py`
  (`NOTEBOOK_FIGURES`), e uma ligação a `docs/NATIONAL_ACCOUNTS.pt.md`,
  que passa a ser uma página do site. A secção dos notebooks já não diz
  que todos correm com dados sintéticos.
- Notebook 13, `13_investment_floor_and_market_prices`: a forma linear
  da parte reinvestida estimada em todas as linhas do painel da UE,
  incluindo os anos de prejuízo (`η̂` = 0,15, erro 0,18; `μ̂` = 0,063),
  contra o `η` = 1 calibrado no notebook 11; nenhuma saída de capital pelo
  investimento (o coeficiente de saída tem o sinal errado), mas um piso do
  investimento bruto em 0,69 das amortizações (erro 0,18); e, com preços
  de mercado, um crescimento equilibrado interior estável dos setores
  mercantis de Portugal para todo `η` ≤ 0,9, com o piso a amortecer a
  queda do capital depois de um choque de preço.
- Notebook 12, `12_incremental_profit_rates`: a tese de Shaikh de que a
  concorrência iguala as taxas de lucro incrementais, e não as médias, no
  painel setorial da UE. Os diferenciais da taxa incremental são sobretudo
  transitórios (4–14% da variância é permanente, contra 74–78% nas taxas
  médias), mas não se igualam (uma dispersão permanente de 6–8 pp, metade
  da das taxas médias), e têm muito ruído. O capital segue o diferencial
  da taxa média (`μ̂` = 0,14 com `η` = 1); o diferencial incremental nada
  acrescenta quando entram os dois. O termo de mobilidade do modelo mantém
  a taxa média.
- A taxa de lucro incremental de Shaikh em `src/mobility_estimation.jl`:
  `compute_incremental_panel` acrescenta o rendimento do investimento novo,
  a variação do lucro bruto sobre o investimento bruto que a precedeu (real,
  ou a preços correntes; num ano ou em vários), e o seu diferencial face à
  média do país ponderada pelo investimento, ao lado do diferencial da taxa
  média de `compute_mobility_panel`. `estimate_persistence` estima a
  regressão de persistência dos lucros (a rapidez com que os diferenciais
  fecham e o diferencial que cada setor mantém no longo prazo), e
  `hp_filter` alisa uma série para gráficos. O extrato setorial da UE ganha
  `GVA_volume` e `GFCF_volume` (volumes encadeados) para fluxos reais; todos
  os valores existentes ficam iguais.
- Notebook 11, `11_reinvestment_and_mobility`: a função de investimento do
  modelo no painel setorial da UE. Permitir que o reinvestimento se afaste
  de uma parte fixa torna `μ̂` positivo para qualquer `η` (0,05 com `η` = 0,
  0,13 com 1, amostra aparada), mas o painel não identifica `η` (o ajuste
  muda 1,1%): o investimento segue o excedente próprio a cerca de um
  décimo da parte média, e o nível do próprio modelo ajusta 57–82% pior.
  Calibrando `η` = 1, `μ̂` = 0,13 (erro 0,04), positivo em todas as
  verificações. A parte reinvestida bruta não mudou depois de 2008 (as
  amortizações subiram), pelo que não é preciso um `σ_schedule`. No modelo,
  `η` = 1 deixa os setores pouco rentáveis acumular até a taxa de lucro
  chegar a zero.
- Parte reinvestida que cai com a rentabilidade, e um calendário:
  `simulate_Ndept(_custom)(...; η = 0.0, σ_schedule = nothing)` no sistema
  acoplado. Cada departamento reinveste `σ_c,ᵢ·m(t)·(r̄/rᵢ)^η` do seu
  excedente (`_reinvestment_share`): `η` é a elasticidade à rentabilidade
  relativa, `m(t)` um multiplicador constante por troços (o integrador pára
  nas quebras). Os valores por omissão deixam a dinâmica idêntica bit a
  bit. Jacobianos e Hessianos exatos (também através do racionamento),
  `parameter_jacobian(:η)` e `with_parameter(:η)` funcionam; não disponível
  com `market_prices`, e as ferramentas de crescimento equilibrado rejeitam
  um calendário.
- `estimate_fe_ols` (`src/mobility_estimation.jl`): OLS com vários
  regressores e quaisquer efeitos fixos, com erros clássicos, de
  Driscoll–Kraay e agrupados por país; `estimate_mobility` passa a ser o seu
  caso com um regressor (mesmos resultados), e o notebook 10 usa-o.
  `compute_investment_panel` acrescenta ao painel de mobilidade a taxa de
  investimento bruto, `S/K`, a taxa de lucro média do país e a parte
  reinvestida de cada país × setor; `estimate_investment_function` estima a
  função de investimento do modelo, `σ_c·(r̄/r)^η·S` mais o termo de
  mobilidade, numa grelha de `η` (com um limite opcional para `r/r̄`).
- Notebook 10, `10_eu_sectoral_mobility`: `μ` entre os 15 setores de
  mercado de 26 países da UE, sem rede, a partir de
  `data/eurostat_eu_sectors.csv`, com efeitos país × setor e país × ano (e
  setor × ano), erros agrupados por país. `μ̂` ≈ −0,14 (erro 0,05) em todas
  as especificações, com as caudas aparadas, com o diferencial
  instrumentado pelo seu desfasamento, e em 21 de 26 países; a estimativa
  positiva de Portugal é a exceção. O investimento líquido sobe com o
  diferencial (0,08), mas menos do que uma parte comum de reinvestimento do
  excedente exigiria (0,21): o que o painel rejeita é o `σ_c` comum do
  modelo. Ano a ano, `μ̂ₜ` é negativo até 2009 e perto de zero depois
  (quebra em 2008: −0,16 para −0,06, t = 2,3), mas a resposta do
  investimento líquido ao diferencial não mudou; a parte reinvestida
  líquida de amortizações caiu para metade (0,19 para 0,10). A quebra não
  está em `μ`.
- `src/mobility_estimation.jl`: `compute_mobility_panel` constrói o painel
  da equação de mobilidade do capital a partir das contas por ramo, país a
  país (transferência `R = I − σS`, que soma zero em cada país-ano, e
  desvio face à taxa de lucro média ponderada pelo capital);
  `estimate_mobility` estima `μ` com qualquer conjunto de efeitos fixos
  (`demean_fe`, projeções alternadas) e erros de Driscoll–Kraay e
  agrupados por país; `estimate_mobility_between` dá a estimativa entre
  unidades. Os notebooks 9 e 10 usam-nas (os resultados do notebook 9 não
  mudam).
- `data/eurostat_eu_sectors.csv`: contas por ramo do Eurostat para as 19
  secções NACE de 26 países da UE (UE27 sem Malta), construído por
  `data/build_eurostat_sectors.jl` com `_fetch_eurostat_sections_by_geo`
  (um pedido por série para todos os países), com um ficheiro de
  proveniência. Substitui o extrato só de Portugal; as linhas de Portugal
  não mudam.
- Notebook 9, `09_sectoral_mobility`: o coeficiente de mobilidade do capital
  `μ` entre os 15 setores de mercado de Portugal, 2002–2023, sem rede, a
  partir das linhas de Portugal de `data/eurostat_eu_sectors.csv`. A transferência é o investimento líquido para além de uma
  parte comum do excedente próprio. Dentro de cada setor `μ̂` ≈ 0,11 (erro de
  Driscoll–Kraay 0,05), mas −0,19 a −0,35 com os trabalhadores por conta
  própria imputados, porque o excedente entra dos dois lados; entre setores
  −0,31. Portanto, estes dados não identificam `μ` entre setores.
- Inputs intermédios importados na reconstrução do output bruto:
  `fetch_eurostat_import_coefficients` (`mⱼ = IMPⱼ/P1ⱼ` a partir da linha
  `IMP` da IOT, `import_coefficients_from_iot`,
  `aggregate_import_coefficients`), um novo campo `import_coefficients` em
  `CalibratedParameters` nos caminhos Eurostat, e `import_coefficients` em
  `simulate_Ndept_custom`, para que com a matriz doméstica real
  `xⱼ = Wⱼ/(1 − Σᵢ A[i,j] − mⱼ)`. `_gross_output` centraliza a reconstrução,
  e `_ensure_output_admissibility` aceita `m`. Portugal: a parte de setores
  racionados não muda, e a acumulação sobe 8% (10 setores) e 31% (19).
  Opcional.
- Notebook 7, `07_eu_profit_rates`: `e`, `k` e `r` para os 27 Estados-Membros
  da UE e o agregado UE27, 1995–2024, a partir de dados reais do AMECO, sem
  rede. Ajusta as remunerações aos trabalhadores por conta própria, decompõe
  exatamente a variação de `r` em exploração e composição, e mostra que a
  valorização `:current` inverte a tendência de `k`.
- `data/ameco_eu27.csv`, o extrato estático do AMECO que o notebook lê
  (edição de 2026, sem os anos de previsão), com `data/build_ameco_eu.jl`
  para o reconstruir e `data/ameco_eu27_PROVENANCE.md`.
- `self_employed = :imputed` em `calibrate_with_ameco_data`,
  `calibrate_with_ameco_v2` e `analyze_time_series_with_data`: conta cada
  trabalhador por conta própria com a remuneração média de um empregado.
  Opcional; ver `docs/LIMITATIONS.md` item 4.
- `self_employed = :imputed` também nos caminhos setoriais:
  `calibrate_portugal_model(...; data_source = :eurostat)`,
  `fetch_portugal_eurostat_data` e `calibrate_with_ameco_data(...;
  sector_data = :eurostat)`, que antes o recusava. A imputação é feita por
  secção NACE, nas 19 secções antes da agregação, a partir dos empregados do
  Eurostat (`fetch_eurostat_sector_employees`, `SAL_DC`), com
  `impute_self_employed`. Para Portugal, 2022, o fator é 2,98 na agricultura
  e 1,05 na indústria transformadora, e o `r` agregado desce de 5,8% para
  3,7%. `check_eurostat_sectoral()` verifica o número de empregados.
  290 testes.
- Notebook 8, `08_capital_mobility`: estima o coeficiente de mobilidade do
  capital do modelo, `μ`, a partir dos fluxos de capital na UE27
  (financiamento externo líquido contra o diferencial de taxa de lucro
  desfasado), 1996–2024. Entre países `μ̂` ≈ 0,33 sem os centros
  financeiros, perto do valor por omissão de 0,3; dentro de cada país é
  nulo em média, 0,15 antes de 2008 e −0,27 depois.
- SpatialEconometrics.jl como dependência só do notebook 8, fixada num
  commit em `install_deps.jl`; `--notebook-test` instala só o que
  `test/notebooks.jl` precisa, e é o que a CI usa.
- `valuation = :current_cost` em `analyze_time_series_with_data`: preços
  correntes com o stock de capital ao custo de substituição corrente, a
  base de preços da própria calibração.

### Obsoleto
- `valuation = :consistent_gfcf` em `analyze_time_series_with_data` passa a
  significar `:current_cost`, com um aviso. Deflacionava salários e
  depreciação pelo deflator do investimento mas o produto pelo deflator do
  PIB, pelo que o seu `e` não era a taxa a preços correntes e o seu `r`
  ficava alto demais; deflacionar também o produto pelo deflator do
  investimento dá exatamente o `e`, o `k` e o `r` de `:current_cost`. O
  seu `k` não muda (`docs/LIMITATIONS.md` §9).

### Alterado
- O artigo (`paper/main.tex`) é atualizado com o trabalho feito desde que
  foi congelado:
  - uma nova Secção 5.8 estima os parâmetros de acumulação no painel
    setorial da UE (Tabela 5, Figura 12), a partir do novo script offline
    `paper/estimation.jl`, incluindo taxas de lucro médias contra
    incrementais (Shaikh);
  - as Secções 5.2 e 6.1 tomam o stock de capital a custo corrente
    (`valuation = :current_cost`) como referência para as taxas de lucro
    de Portugal e Espanha, tratam a série sem ajuste como a
    inconsistência de valoração que é, retiram a variante "deflacionada
    pelo investimento" (deflacionava produto e salários por índices
    diferentes, pelo que o seu `e` não era o de preços correntes, e dava
    o antigo limite superior de 15,1%), reportam o ajuste dos
    trabalhadores por conta própria e juntam a UE27 a partir do extrato
    estático do AMECO (novo script offline `paper/eu_profit_rates.jl`).
    Os números são macros (`figures/ameco_stats.tex`,
    `figures/eu_stats.tex`);
  - a Secção 5.6 situa o `μ_v` estimado face ao ponto de Hopf da economia
    portuguesa calibrada;
  - a Secção 5.7 ganha a Tabela 4b (inputs importados, o balanço
    descontado, a matriz de bens de capital, um `σ_v` empírico);
  - as Secções 4.3 e 5.1 apresentam o inventário permanente por ativo e
    as variantes com trabalhadores por conta própria e só setores
    mercantis;
  - a Secção 3.4 descreve a dinâmica guiada pelo TSSI;
  - o resumo, a introdução, as limitações e a conclusão são revistos em
    conformidade.

  As figuras e tabelas existentes não mudam.

### Corrigido
- `system_hessian` com `rationing = true` falhava: a derivada do ponto fixo
  do racionamento pelo teorema da função implícita era só de primeira
  ordem. `_rationing_fixed_point` aplica o teorema uma vez por nível de
  `Dual`, pelo que as segundas derivadas (e de ordem superior) através do
  racionamento são exatas; verificado contra diferenças finitas do
  Jacobiano e contra a forma fechada do exemplo de 2 setores. O cálculo dos
  valores não muda (`paper/figures/jacobian_stats.tex` regenera-se igual).
  296 testes.
- `calibrate_with_ameco_data` (`sector_data = :fixed`) dividia o stock de
  capital do AMECO a preços constantes de 2020 pelas remunerações a preços
  correntes, pelo que `k` ficava baixo em todos os anos depois de 2020
  (17–25% em 2024 na Alemanha, em Portugal e na Polónia). O stock é agora
  revalorizado com o deflator da FBCF, e o `k` calibrado é igual à série
  temporal `:consistent_gfcf`.
- Agregados do AMECO (UE27, área do euro): a API SDMX devolve até três
  métodos de agregação por ano, e `_fetch_sdmx_series` ficava com a última
  linha recebida, muitas vezes a média de taxas de crescimento ponderada em
  PPS (PIB da UE27 em 2000: 7 348 mil milhões em vez dos 7 885 mil milhões
  da agregação padrão). `_select_agg_method` mantém agora a agregação padrão,
  ou a média ponderada em euros quando é a única. Os países individuais não
  eram afetados. Testado sem rede.
- Anos de previsão da AMECO: quando não se consegue ler o ano da edição na
  coluna `LAST UPDATE` do SDMX, `fetch_ameco_data` avisa agora que as
  previsões não podem ser identificadas, em vez de as manter em silêncio.
  A regra é uma função pura, `_apply_forecast_rule`, testada offline. Ver
  `docs/LIMITATIONS.pt.md` item 12.
- Artigo: o resumo e as Secções 5.4 e 6.2 diziam que não existem séries reais de
  acumulação por setor. O Eurostat publica investimento, stock de capital
  líquido e consumo de capital fixo por setor, e o pipeline já os obtém; o
  texto diz agora que os mecanismos de acoplamento não foram calibrados com
  essas séries, e porque é que isso é um problema à parte.
- `docs/PROJECT_STATUS.pt.md`: o número atual de testes, em vez de 111.

## [1.1.0] — 2026-10-29

DOI desta versão (Zenodo): [10.5281/zenodo.23769203](https://doi.org/10.5281/zenodo.23769203). Para citar todas as versões, use o DOI conceptual acima.

### Adicionado
- **Site** no GitHub Pages (<https://randsley.github.io/MarxKapital/>), em
  inglês e português: o README, as limitações, o estado do projeto, o
  glossário e o registo de alterações, os seis notebooks Jupyter em HTML e
  o PDF do artigo. Gerado a cada push para `main` por
  `.github/workflows/pages.yml` (`.github/pages/build_site.py`).
- `CalibratedParameters.e_raw`: a taxa de exploração antes do piso de 0,1,
  nos caminhos INE e AMECO (`e == max.(0.1, e_raw)`).
- Artigo, Secção 5.1: a Tabela 3 lista os setores no piso com `e` e `r`
  brutos e impostos, e o texto dá a taxa de lucro agregada com e sem o piso
  (6,12% e 5,80% para Portugal 2022), tudo gerado por
  `paper/generate_results.jl` (`figures/table3_floor.tex`,
  `figures/floor_stats.tex`). Ver `docs/LIMITATIONS.pt.md` item 8.
- **Procura final real** a partir das colunas de utilização final da IOT já
  usada para `A` (`NAIO_10_CP1700`, uso doméstico): `final_demand_from_iot`,
  `fetch_eurostat_final_demand`, `aggregate_final_demand` e o campo
  `CalibratedParameters.final_demand` (nos caminhos Eurostat; `nothing` nos
  restantes). Dois usos na dinâmica: `consumption_basket` (quotas reais do
  consumo das famílias como cabaz do modelo cruzado) e
  `exogenous_demand_share` (racionamento líquido do consumo final e das
  exportações, novo argumento `final_demand_share`). O download da IOT fica
  em cache durante a sessão.
- `simulate_Ndept_custom(...; A = ...)`: simula com uma matriz técnica dada
  (por exemplo, a `A` real de uma calibração) em vez de uma aleatória.
- Artigo, Secção 5.7 e Tabela 4: os dois usos na calibração portuguesa. Ver
  `docs/LIMITATIONS.pt.md` itens 1 e 11.
- `tssi_valuation(...; depreciation = :historical)`: depreciação a custo
  histórico, a partir de um valor contabilístico do capital fixo por setor
  comprado a preços TSSI desfasados (devolvido como `book_value`). O valor
  por omissão `:base` não muda. Ver `docs/LIMITATIONS.pt.md` item 10.
- **Fricção de saída** (`exit_friction = ε`, modelos acoplado e
  cross-dual, por omissão 0 = desligada): as saídas de capital de um setor
  são amortecidas por `sᵢ/(sᵢ + ε)` à medida que a sua quota `sᵢ` diminui,
  com as entradas reescaladas para que os termos de mobilidade continuem a
  somar exatamente 0 (`_mobility_flow`). Também parâmetro de continuação
  (`with_parameter(p, :exit_friction, θ)`). Artigo, Secção 5.6 e tabela da
  fricção de saída: menores quotas setoriais com e sem fricção. Ver
  `docs/LIMITATIONS.pt.md` item 11.

## [1.0.0] — 2026-10-29

DOI desta versão (Zenodo): [10.5281/zenodo.23750616](https://doi.org/10.5281/zenodo.23750616). Para citar todas as versões, use o DOI conceptual acima.

### Adicionado
- **Notebooks** (`notebooks/`, em inglês, offline): seis notebooks Jupyter
  gravados com as saídas (fundamentos da acumulação; valores, preços e
  fronteira salário-lucro; calibração e choques salariais; setores
  acoplados e diferenciação automática; valorização TSSI; crescimento
  equilibrado, ciclos e caos) e três notebooks Pluto interativos (fronteira
  salário-lucro, acumulação com acoplamento e choque salarial, ciclos de
  acumulação no modelo cruzado). Guia em `notebooks/README.md`.
- `test/notebooks.jl`: teste de fumo que corre todos os notebooks offline
  (sem as células marcadas `slow`), em CI depois da suite principal.
  `install_deps.jl --notebooks` instala IJulia, Pluto, PlutoUI e JSON;
  `notebooks/strip_outputs.jl` deixa só o PNG de cada gráfico nas saídas
  gravadas.

### Alterado (incompatível)
- **O código passa a estar em inglês.** Todas as funções, tipos, campos,
  constantes, argumentos nomeados, símbolos, campos devolvidos e colunas
  de DataFrame, ficheiros, comentários, docstrings e mensagens foram
  traduzidos (grafia dos EUA). É uma rutura sem aliases: código escrito
  para a v0.8.x tem de ser atualizado. `docs/GLOSSARY.md` faz a
  correspondência de cada nome antigo com o novo. Exemplos:
  `simular_Ndept(…; acoplado = true, racionamento = true)` →
  `simulate_Ndept(…; coupled = true, rationing = true)`;
  `calibrar_modelo_portugal(ano = 2022, fonte_dados = :eurostat)` →
  `calibrate_portugal_model(year = 2022, data_source = :eurostat)`;
  `Departamento` → `Department`; `ParâmetrosCalibrados` →
  `CalibratedParameters`; `:sintético` → `:synthetic`.
- Ficheiros renomeados: `estruturas.jl` → `types.jl`, `nucleo.jl` →
  `core.jl`, `analise.jl` → `analysis.jl`, `distributiva.jl` →
  `distribution.jl`, `choques.jl` → `shocks.jl`, `diferenciacao.jl` →
  `differentiation.jl`, `cruzado.jl` → `cross_dual.jl`, `crescimento.jl` →
  `growth.jl`, `bifurcacao.jl` → `bifurcation.jl`, `calibracao_pt.jl` →
  `calibration_pt.jl`, `visualizacao.jl` → `plotting.jl`, `exemplos.jl` →
  `examples.jl`; scripts do artigo `gerar_resultados.jl` →
  `generate_results.jl`, `jacobiana_bifurcacao.jl` →
  `jacobian_bifurcation.jl`, `acumulacao_bifurcacao.jl` →
  `accumulation_bifurcation.jl` (e `figures/acumulacao_stats.tex` →
  `figures/accumulation_stats.tex`).
- As strings de dados estão em inglês: nomes de países AMECO
  (`"Alemanha"` → `"Germany"`), as chaves de `AMECO_VARIABLE_CODES`, os
  títulos das secções NACE e os setores macro (`"Primary"`, `"Secondary"`,
  `"Tertiary"`). As chaves de metadados são `"source"`/`"year"`. A pasta
  de download AMECO por omissão é `./ameco_data` (ficheiro
  `ameco_full.txt`).
- A agregação INE intermédia é `:medium` (era `:média`); as siglas de
  contas nacionais usam as formas inglesas (VAB → GVA, FBCF → GFCF,
  CCF → CFC, PIB → GDP, IPC → CPI).
- A documentação passa a ter o inglês como versão principal:
  `CHANGELOG.md`, `docs/LIMITATIONS.md` (era `LIMITACOES`) e
  `docs/PROJECT_STATUS.md` (era `ESTADO_DO_PROJETO`), cada um com uma
  versão portuguesa `.pt.md`. As entradas abaixo desta mantêm os nomes
  portugueses com que foram escritas.

### Corrigido
- **Os anos de previsão da AMECO eram lidos como dados.** As séries AMECO
  incluem as previsões da Comissão para o ano da edição e o seguinte, e a
  resposta SDMX não as assinala, pelo que uma calibração para 2026 ou uma
  série temporal até 2027 usava previsões sem aviso. `fetch_ameco_data` lê
  agora o ano da edição de `LAST UPDATE` e retira esses anos no caminho
  SDMX, com aviso, registando o último ano observado em
  `data.notes["last_actual_year"]`; um ano de calibração para lá dele recua
  para esse ano. `include_forecasts=true` mantém-nos (também em
  `calibrate_with_ameco_v2` e `analyze_ameco_time_series`). Ver
  `docs/LIMITATIONS.pt.md` item 12.
- `docs/LIMITATIONS.pt.md` item 7 atualizado: nenhum caminho deduz ainda
  10% fixos do stock, e o desvio do inventário perpétuo face ao stock
  reportado é maior do que o documento dizia (−28% no agregado em 2022, de
  +11% a −36% por setor).
- **Calibração AMECO com pesos fixos** (`calibrate_with_ameco_data`,
  `sector_data=:fixed`, o caminho por omissão): deduzia como depreciação
  10% do stock de capital em vez do CCF real da AMECO, e repartia o stock
  por `[0.10, 0.35, 0.55]`, o que dava taxas de lucro negativas no Primário
  (e no Secundário com dados sintéticos), com `e` no piso 0.1. Usa agora a
  série `UKCT`, repartida como o VAB, e quotas de stock do Eurostat
  (`[0.02, 0.16, 0.82]`); `r = e/(k+1)` com o `e` já com piso, e os setores
  no piso são reportados. Ver `docs/LIMITATIONS.pt.md` item 4.
- `compare_ameco_countries`: as colunas `GDP` e `Wage_Share` mediam o
  capital adiantado `Σ(C+V)` e `ΣV/Σ(C+V)`; medem agora o VAB e `ΣV/ΣVAB`.

## [0.8.0] — 2026-10-28

DOI desta versão (Zenodo): [10.5281/zenodo.23735182](https://doi.org/10.5281/zenodo.23735182). Para citar todas as versões, use o DOI conceptual acima.

### Adicionado
- `expoentes_lyapunov` (`src/bifurcacao.jl`): maiores expoentes de
  Lyapunov do sistema normalizado (método de Benettin, jacobiana exata),
  e `histerese_simulada`: varrimento do parâmetro para cima e para baixo
  por simulação, para detetar atratores coexistentes.
- **Resultado:** o regime irregular dos ciclos de acumulação é caótico
  (maior expoente positivo, robusto à condição inicial, tolerância e
  duração; dois expoentes positivos a `μ_v` alto), e um ciclo estável
  coexiste com o toro numa janela de `μ_v` (histerese). Artigo, Secção
  5.6 e figura nova (expoentes e histerese), atualizados.

## [0.7.0] — 2026-10-28

DOI desta versão (Zenodo): [10.5281/zenodo.23718359](https://doi.org/10.5281/zenodo.23718359). Para citar todas as versões, use o DOI conceptual acima.

### Adicionado
- **Diferenciação automática** (`src/diferenciacao.jl`, ForwardDiff):
  jacobiana exata do lado direito da EDO (`jacobiana_sistema`, também
  com `racionamento=true`), sensibilidade a parâmetros
  (`jacobiana_parametro`), hessianas (`hessiana_sistema`), curvatura
  exata da fronteira salário-lucro (`curvatura_fronteira`) e espetro do
  mapa de racionamento no ponto fixo (`jacobiana_racionamento`: valores
  próprios, `α_max`, `α` ótimo). O ponto fixo do racionamento é
  diferenciado pelo teorema da função implícita (`_racionamento_dual`).
- **Resultado:** a jacobiana do mapa de racionamento é triangular com os
  setores ordenados por ρ*, com espetro real em `[−1, 0]`, e `−1` é valor
  próprio assim que algum setor é racionado. A iteração amortecida
  converge localmente para todo `α ∈ (0, 1)`; `α = 1` está exatamente
  numa fronteira de flip. Verificado nos 270 casos do sweep de
  `paper/monte_carlo.jl` e provado em `paper/main.tex` (Proposição 1).
- **TSSI** (`src/tssi.jl`): valorização temporal de sistema único ao
  longo de trajetórias, com desfasamento de produção τ fixo
  (`valorizar_tssi`, `mapa_tssi`, `preços_simultâneos`,
  `estabilidade_tssi`, `comparar_tssi_simultaneo`). Camada de
  valorização apenas; a dinâmica não muda.
- **Bifurcações** (`src/bifurcacao.jl`, BifurcationKit): continuação de
  pontos fixos de mapas com classificação por multiplicadores (fold,
  flip, Neimark–Sacker) — `continuar_ponto_fixo`,
  `bifurcacao_racionamento`, `bifurcacao_tssi`, `plotar_bifurcacao`.
- `paper/jacobiana_bifurcacao.jl` e as novas Secções 3.4, 3.5 e 5.5 do
  artigo (figuras 7–9). Os números citados são gerados em
  `paper/figures/jacobian_stats.tex`, que o artigo lê diretamente.
- Dependências novas: `ForwardDiff`, `BifurcationKit` (`install_deps.jl`).
- **Dinâmica cruzada** (`src/cruzado.jl`, opcional com
  `preços_mercado=true`): preços de mercado que respondem ao excesso de
  procura (`β`), lucros e mobilidade de capital a esses preços
  (Flaschel–Semmler), lei de Walras exata. Sem ela não há crescimento
  equilibrado interior.
- **Mobilidade do capital variável** `μ_v` (desligada por omissão), no
  sistema acoplado e no cruzado; o termo soma exatamente 0.
- **Crescimento equilibrado** (`src/crescimento.jl`): sistema normalizado
  no simplex (`sistema_normalizado`, `simular_normalizado`), raios de
  crescimento equilibrado por Newton com jacobiana exata
  (`crescimento_equilibrado`), `indicadores_crescimento`, `com_parâmetro`
  e o varrimento da parcela salarial (`varrimento_salarial`, uniforme ou
  proporcional).
- **Bifurcações da acumulação** (`src/bifurcacao.jl`):
  `bifurcacao_acumulação` (Hopf com forma normal, continuação de
  ciclos-limite por colocação com multiplicadores de Floquet),
  `ciclo_simulado` (verificação por simulação, secção de Poincaré) e
  `curva_hopf` (fronteira de Hopf no plano parcela salarial × `μ_v`).
- **Resultado:** o crescimento equilibrado perde estabilidade num Hopf
  supercrítico em `μ_v` em todas as 30 economias aleatórias testadas; a
  fronteira de Hopf sobe com a parcela salarial.
- `paper/acumulacao_bifurcacao.jl` e as novas Secções 3.6 e 5.6 do artigo
  (figuras 10–11), com os números em `paper/figures/acumulacao_stats.tex`.

### Alterado
- **Relaxação por omissão do racionamento: 0.5 → 2/3**
  (`RELAXAÇÃO_PADRÃO`, usada por `_resolver_racionamento`,
  `jacobiana_racionamento` e `bifurcacao_racionamento`). Com espetro em
  `[−1, 0]` e os modos 0 e −1 sempre presentes, 2/3 minimiza o raio
  espectral (1/3 em vez de 1/2): ≈30% menos iterações (média 18.0 vs.
  25.8 no sweep de 270 casos), convergência em todas as 6870 execuções
  por valor de α (pontos iniciais aleatórios e oferta muito escassa
  incluídos; Tabela 2 do artigo). O ponto fixo não muda (diferença
  ≤ 2.4e-9 na trajetória da Figura 4).
- `README.md` passa a ser a versão inglesa (por omissão); a portuguesa
  está em `README.pt.md`.
- `sistema_Ndept_io!` e `_resolver_racionamento` são genéricos no tipo de
  número (aceitam `ForwardDiff.Dual`). O fallback de preços (π = 1)
  passa a apanhar só sistemas singulares (`ErrorException`) e relança
  outros erros, em vez de os mascarar (`_razão_preço_valor`).

## [0.6.1] — 2026-07-30

### Adicionado
- `CITATION.cff` e `.zenodo.json`: metadados de citação e arquivo,
  preparando o repositório para a integração GitHub-Zenodo (release
  sem alterações funcionais, só para acionar o primeiro arquivo
  Zenodo depois de ativada a integração).

## [0.6.0] — 2026-07-30

### Corrigido
- **Matriz técnica A usava o dataflow errado do Eurostat.** Uma auditoria
  pedida em revisão externa do artigo em `paper/` (destinada a quantificar
  o efeito de um passo de "clipping" de margens) revelou que
  `NAIO_10_CP1620` — usado desde a primeira integração da matriz real —
  não é a tabela IOT simétrica, mas sim "Table of trade and transport
  margins", uma tabela satélite pequena. Construir `A` a partir dela
  subavaliava os fluxos intersetoriais em mais de uma ordem de grandeza
  (consumo intermédio total implícito ≈8.8 mil M€ para Portugal 2020,
  contra um verdadeiro ≈177.8 mil M€) e explicava o raio espectral
  implausivelmente baixo (ρ(A)≈0.11-0.15) e o `R_max` implausivelmente
  alto (≈600-700%) reportados até agora. Corrigido com `NAIO_10_CP1700`
  (a tabela real), `stk_flow=DOM` (só uso doméstico — a tabela publica
  também `IMP`/`TOTAL`, ao contrário da anterior). Verificado: zero
  células negativas, reconciliação exata contra o `P1` (output bruto)
  publicado pela própria tabela, ρ(A)≈0.52-0.60, `R_max`≈68-91%. Ver
  `docs/LIMITATIONS.pt.md` item 4-bis, `paper/matrix_audit.jl`.
- **Output bruto do modelo dinâmico (`sistema_Ndept_io!`) omitia consumo
  intermédio circulante.** Os mecanismos `realização`/`racionamento`
  usavam `O=W=δC+V+S` (um fluxo tipo valor-acrescentado) como oferta,
  não gross output no sentido usado para construir `A`. Corrigido
  reconstruindo o output bruto genuíno `x=W/(1-Σᵢ A[i,j])` a partir da
  própria identidade custo-output do modelo, sem novo estado — válido
  só para as matrizes sintéticas fechadas usadas nestas simulações
  (nunca aplicado à matriz real do Eurostat, de uso doméstico). A
  condição de admissibilidade (`Σᵢ A[i,j]<1`) é agora verificada e
  corrigida uma única vez quando a simulação é montada
  (`_garantir_admissibilidade_output`), não reclamada a cada avaliação
  do lado direito da EDO.
- **Procura de investimento no racionamento aplicava A à despesa, não ao
  output.** `_resolver_racionamento` recebia `σ_c,ⱼSⱼ` (despesa de
  investimento planeada) diretamente; corrigido para `Δxⱼ=σ_c,ⱼSⱼ·xⱼ/Cⱼ`
  (expansão de output desejada, via o rácio capital-output corrente),
  para que `A` seja aplicada a uma grandeza em escala de output,
  consistente com a sua própria definição.
- **Termo de mobilidade de capital não conservava capital constante
  agregado.** `r̄` era a razão agregada `ΣS/Σ(C+V)`, que não garante
  `Σᵢμ(rᵢ-r̄)Cᵢ=0`. Corrigido usando a média de `r` ponderada por `C` — a
  única escolha para a qual a soma é exatamente zero por construção.
- **Série temporal AMECO (`analisar_série_temporal_com_dados`) deduzia
  uma depreciação fixa de 10% do stock de capital**, em vez de consumo
  de capital fixo (CCF) real — isto quebrava a invariância algébrica que
  `e=(Y-V-CCF)/V` deve ter sob um deflator comum aplicado a `Y`, `V` e
  CCF. Corrigido usando a série real de CCF da AMECO (item `UKCT`);
  `deflator_FBCF` também acrescentado a `MAPA_AMECO_SDMX`, para testar
  sensibilidade à escolha do deflator (`valorização=:consistente_fbcf`).
  Verificado: `e` agora idêntico entre convenções de valorização para
  todos os anos, Portugal e Espanha.
- Tabela de calibração setorial (usada em `paper/gerar_resultados.jl`)
  reconstruía VAB como `C+V+e·V` (uma stock somada a fluxos), em vez de
  reportar o VAB real já calculado pelo pipeline — somava duas ordens de
  grandeza a menos que o total nacional. `ParâmetrosCalibrados` ganhou um
  campo `VAB` real.

### Adicionado
- `capital_transferido(d)`/correção de `valor_produto(d)` em
  `estruturas.jl`: distingue capital constante *avançado* (stock, `d.c`)
  de capital constante *transferido* num período (`δ·c`) — a magnitude
  correta a somar com fluxos anuais.
- `paper/` (novo): artigo académico completo em LaTeX combinando
  metodologia (o modelo, os três mecanismos de acoplamento, o
  racionamento como ponto fixo com prova de existência e antitonicidade)
  e aplicação empírica a Portugal, com todas as figuras/tabelas
  reproduzíveis a partir de dados reais (`gerar_resultados.jl`,
  `monte_carlo.jl` — sweeps sistemáticos de convergência e dispersão,
  `matrix_audit.jl` — auditoria da matriz técnica).
- 63 novos testes em `test/runtests.jl` (48→111): invariância de `e`
  sob deflator, conservação exata da mobilidade, sensibilidade do
  racionamento a condições iniciais/ordem/tolerância, reconstrução de
  output bruto, admissibilidade da reconstrução (caso normal e caso de
  rescala), entre outros.

## [0.5.0] — 2026-07-28

### Adicionado
- `_resolver_racionamento` (`src/nucleo.jl`) e o kwarg `racionamento=true`
  em `sistema_Ndept_io!`/`simular_Ndept`/`simular_Ndept_customizado`
  (tem precedência sobre `realização`): racionamento de quantidades exato
  por setor à Bénassy/Barro-Grossman, com tecnologia Leontief — o
  reinvestimento realizado de cada setor fica limitado pelo input mais
  escasso, e o racionamento propaga-se entre fornecedores/compradores.
  Resolvido por iteração de ponto fixo com sub-relaxação (necessária — a
  versão sem relaxação oscila indefinidamente, confirmado num exemplo de 2
  setores) dentro do cálculo do lado direito da EDO — sem transformar o
  sistema numa DAE nem depender de `NonlinearSolve.jl`. Verificado com um
  exemplo de solução fechada (`ρ₁=√0.8`) e por robustez em 20+ combinações
  seed/μ e em N=19, sem falhas de convergência.
- `calcular_stock_capital_pim` (`src/eurostat_sdmx.jl`) e o kwarg
  `inventário_perpétuo=true` em `calibrar_modelo_portugal`/
  `calibrar_com_ameco_v2`: stock de capital calculado pelo método do
  inventário perpétuo (`Kₜ=(1-δ)Kₜ₋₁+FBCFₜ`, `δ` estimado por setor a
  partir de CCF/stock no ano de referência), em vez do valor reportado
  diretamente pelo Eurostat. Degrada por setor (não globalmente) quando a
  série de FBCF de um setor não chega ao ano pedido. Verificado com dados
  reais de Portugal: a série PIM acompanha o stock reportado ao longo de
  22 anos, com desvio moderado e crescente (esperado — taxa de
  depreciação única por setor, não diferenciada por tipo de ativo).

## [0.4.0] — 2026-07-28

### Adicionado
- CI headless via GitHub Actions (`.github/workflows/test.yml`), Julia 1.10 e 1.
- `sistema_Ndept_io!` (opcional, `acoplado=true` em `simular_Ndept`/`simular_Ndept_customizado`):
  acopla a matriz técnica A à dinâmica de N departamentos via um termo de
  mobilidade de capital `μ·(rᵢ − r̄)·Cᵢ`, com `rᵢ` calculado sobre capital
  valorizado a preços de produção de Sraffa. `sistema_Ndept!` mantém-se como
  a versão "setores independentes" por omissão. Ver `docs/LIMITATIONS.pt.md` item 1.
- `calcular_taxas_lucro_precos(sol, p)` em `src/analise.jl`, para reproduzir
  fora da EDO as taxas de lucro ponderadas por preços usadas pelo sistema acoplado.
- `src/ameco_sdmx.jl`: cliente para a API REST SDMX oficial da AMECO
  (`descarregar_ameco_sdmx`, `obter_dados_ameco(..., método=:sdmx)`),
  substituindo o download do ficheiro TXT estático — descontinuado pela
  Comissão Europeia (confirmado 2026-07). Verificado com dados reais de
  Portugal (PIB, emprego, remunerações, FBCF, stock de capital líquido);
  `verificar_sdmx_ameco()` faz uma verificação manual de sanidade. Métodos
  `:auto`/`:download` passam a usar a API SDMX como caminho automático; os
  fluxos `:local`/`:csv` (ficheiro TXT/CSV já descarregado) mantêm-se
  disponíveis. Ver `docs/LIMITATIONS.pt.md` item 3.
- `src/eurostat_sdmx.jl`: dados setoriais reais via API SDMX do Eurostat
  (VAB, remunerações, consumo de capital fixo, emprego, FBCF, stock de
  capital líquido — dataflows `NAMA_10_A64`, `NAMA_10_A64_E`,
  `NAMA_10_A64_P5`, `NAMA_10_NFA_ST`), e matriz técnica `A` real a partir do
  IOT simétrico (`NAIO_10_CP1620`). Opt-in em ambos os caminhos de
  calibração:
  - `calibrar_modelo_portugal(..., fonte_dados=:eurostat)` — 19 setores CAE,
    dados reais e matriz `A` real; lança erro se indisponível (sem
    fallback silencioso).
  - `calibrar_com_ameco_v2(..., dados_setoriais=:eurostat)` — 3 setores
    macro, dados reais e matriz `A` real (ver entrada seguinte); cai para
    os pesos fixos e A aleatória com aviso se o país não tiver cobertura
    Eurostat ou o pedido falhar.
  - `verificar_eurostat_setorial()` faz uma verificação manual de sanidade.
  - Comportamento por omissão em ambos os caminhos inalterado (sintético /
    pesos fixos), suite de testes continua totalmente offline.
- `MAPA_AMECO_SDMX` (`src/ameco_sdmx.jl`) alargado de 6 para 22 das 25
  variáveis de `CÓDIGOS_AMECO_VARIÁVEIS` (consumo privado/público,
  exportações, importações, emprego assalariado, taxa de desemprego,
  população ativa, remunerações por assalariado, produtividade do
  trabalho, IPC, receitas/despesas do governo, saldo orçamental, balança
  corrente, custos unitários de trabalho, dívida pública), mais 2 séries
  calculadas a partir de séries já mapeadas (deflator do PIB, balança
  comercial de bens) — 24/25 no total. Stock de capital bruto confirmado
  indisponível nesta API (não fica "pendente"). Todas verificadas com
  chamadas reais contra Portugal (défice, desemprego e dívida pública 2022
  batem com valores conhecidos).
- `agregar_matriz_io` (`src/eurostat_sdmx.jl`): agregação de matrizes
  técnicas pela fórmula padrão de Leontief (colunas ponderadas pelo VAB/
  output dos setores finos), reutilizável com matrizes reais ou aleatórias.
  Usada para (a) construir a matriz `A` real do caminho AMECO de 3 setores
  a partir da matriz real de 19 setores já limpa — a via direta (agregar os
  fluxos brutos do IOT) tinha sido tentada e rejeitada numa sessão anterior
  por misturar margens de comércio/transporte com serviços genuínos; e (b)
  as novas agregações `:macro`/`:média` do caminho INE (ver entrada
  seguinte). Testada offline com um exemplo sintético verificado à mão.
- `calibrar_modelo_portugal` ganha agregação real para `agregação=:macro`
  (3 setores, mesmos grupos do caminho AMECO) e `:média` (10 setores, nível
  padrão NACE Rev.2 "A10") via `agregar_setores`
  (`src/calibracao_pt.jl`) — antes, ambos os valores eram aceites mas
  silenciosamente ignorados, correndo sempre `:detalhada`. Funciona com
  dados sintéticos ou reais (Eurostat), sem distinção de código.
- `sistema_Ndept_io!` ganha um segundo mecanismo opcional, independente da
  mobilidade de capital: `realização=true` acresce uma pressão de
  realização agregada (`ρ_real = Σmin(Oᵢ,(A·O)ᵢ)/Σ(A·O)ᵢ`, output bruto vs.
  procura intermédia implícita em A) que amortece o reinvestimento quando a
  estrutura técnica não sustenta os outputs correntes — sem introduzir
  variáveis de estado novas nem exigir um solver de equações
  algébrico-diferenciais (DAE, explicitamente fora de alcance). Robustez
  verificada em 20 combinações seed/μ sem falhas do solver.
- `verificar_equilibrio_Ndept(sol, p)` (`src/analise.jl`): generalização a N
  setores de `verificar_equilibrio_2dept`, verificação a posteriori (desvio
  `Oᵢ−(A·O)ᵢ` por setor e `ρ_real` agregado).

### Corrigido
- `MAPA_AMECO_SDMX`: vários mnemónicos herdados de `CÓDIGOS_AMECO_VARIÁVEIS`
  (nunca antes verificados contra a API) estavam errados — `receitas_governo`
  e `despesas_governo` tinham os códigos trocados, e `consumo_privado`/
  `exportações`/`importações` usavam mnemónicos já retirados da API
  (`UNCT`/`UXTG`/`UMTG` → `UCPH`/`UXGS`/`UMGS`). `_obter_série_sdmx` passa a
  aceitar `transformação` e `unidade` (nem todos os capítulos AMECO usam
  TRANSFORMATION=1/UNIT=0).
- `calcular_precos_producao` agora rejeita corretamente `r̄ ≥ R_max` (antes só
  detetava matriz literalmente singular, permitindo preços negativos silenciosos
  acima de R_max apesar do que a docstring prometia).
- `simular_choque_salarial`: `R_max` reportado passa a usar a matriz técnica e
  os coeficientes de trabalho reais da simulação (`p_base.A`, `l ∝ V`), em vez
  de uma matriz auxiliar `A_ref` e `l = ones(N)`. Ver `docs/LIMITATIONS.pt.md` item 2.

## [0.3.0]

### Adicionado
- Integração AMECO para todos os países da base (UE, Área do Euro, EUA, Japão).
- `obter_dados_ameco` com métodos `:auto`, `:download`, `:local`, `:csv`, `:sintético`, `:manual`.
- Download automático da base TXT (`descarregar_ameco_automatico`) e parser de largura fixa (`ler_ficheiro_ameco_txt`).
- Processador de CSV AMECO (`processar_csv_ameco`).
- Calibração a partir de dados AMECO (`calibrar_com_ameco_v2`, `calibrar_com_dados_ameco`).
- Comparação internacional (`comparar_países_ameco`) e séries temporais (`analisar_série_temporal_ameco`).
- Reorganização do código num repositório modular (src/, test/, examples/, docs/).
- Suite de testes (`test/runtests.jl`) e demonstração (`examples/demo.jl`).
- `docs/LIMITATIONS.pt.md` documentando limitações conhecidas.

### Corrigido
- `Statistics` importado explicitamente (mean/std/median/var/cor/quantile).
- Parâmetros da EDO passados como `NamedTuple` (type-stable) em vez de `Dict`.
- `matriz_identidade(N)` substitui usos incorretos da constante `I` do LinearAlgebra.
- Validação de calibração usa histogramas robustos (sem dependência dura de boxplot).
- Eliminado o bug `match_obj` não definido no fluxo de atualização AMECO (função de atualização removida/reescrita).
- `seed` opcional e partilhada nas simulações para reprodutibilidade e comparabilidade base-vs-choque.

### Conhecido (ver docs/LIMITATIONS.pt.md)
- A matriz técnica A não realimenta a dinâmica de N departamentos.
- `R_max` no choque salarial é ilustrativo (matriz auxiliar).
- URLs e formato do parser AMECO são heurísticos.
- Calibração AMECO limitada à agregação macro (3 setores) com pesos fixos.
- Dados por omissão são sintéticos.

## [0.2.0]
- Calibração INE (Portugal) com 19 setores CAE (sintético).
- Fronteira distributiva w-r e validação de taxas de lucro calibradas.

## [0.1.0]
- Modelo de 2 e N departamentos, acumulação via EDOs.
- Valores-trabalho, preços de produção de Sraffa, problema da transformação.
