# extract-verdict

[English](README.md) | **Português**

Uma biblioteca pequena em Ruby que transforma páginas de busca em JSON e diz se a lista é confiável.

A maioria dos scrapers falha em silêncio. O site muda o nome de uma classe, e o scraper continua devolvendo uma lista, só que menor ou com um campo faltando. Aqui toda extração termina com um veredito:

| Veredito | Significado |
|---|---|
| `complete` | A própria página confirma que todos os itens foram lidos |
| `empty` | O site disse, com as palavras dele, que não há resultados |
| `partial` | Os itens são válidos, mas a lista está cortada ou não dá para provar que está inteira |
| `query_changed` | Os itens são válidos, mas o site buscou outra coisa |
| `refused` | O site respondeu com uma mensagem de erro, o que não é o mesmo que não ter resultados |
| `layout_changed` | A página não tem a estrutura esperada, então nenhum item é devolvido |

Suponha que o Hacker News troque a tag da pontuação, e os dois scrapers leem a página antes e depois ([`bench/example.rb`](bench/example.rb)):

```text
before the change
  usual scraper    30 stories, points: 808, 279, 330, 1210...
  extract-verdict  complete: ranks 1 to 30, a full page
after the change
  usual scraper    30 stories, points: 0, 0, 0, 0...
  extract-verdict  layout_changed: expected one span#score_51012156, found 0
```

O scraper comum continua devolvendo 30 notícias. Nada falha, e todas as pontuações estão erradas.

## Funciona?

O [`bench/run.rb`](bench/run.rb) pega 14 páginas salvas e estraga um ponto por vez: apaga, renomeia, move, duplica ou esvazia cada elemento, e corta o download a cada 1% da página. Depois conta os **erros silenciosos**: dados diferentes entregues sem nenhum aviso.

| Erros silenciosos | Mudanças | extract-verdict | Um scraper comum ([`bench/naive.rb`](bench/naive.rb)) |
|---|---|---|---|
| Debian e Hacker News | 9.669 | **1** | 4.799 |
| PubMed | 11.360 | **178** | 2.304 |

Eu escrevi os dois, então a última coluna ilustra o estilo comum; não é uma medição de outras bibliotecas.

Os erros que restam estão em lugares onde a página não tem com o que comparar:

- **175 em títulos do PubMed.** O PubMed põe cada palavra buscada em uma tag própria dentro do título. O título aparece uma vez só, então, se uma dessas tags some ou muda de lugar, nada mais na página mostra isso.
- **4 em avisos que somem inteiros**, como "alguns resultados podem ter sido omitidos" ou "o termo a seguir não foi encontrado".

Um scraper rígido também pode errar para o outro lado e recusar páginas boas. Buscas reais foram mostrando estruturas que as minhas páginas salvas não tinham, e eu as incluí até as buscas novas pararem de achar outras. As últimas rodadas não deram nenhum alarme falso: 31 buscas no Debian e 50 no PubMed, em 22 e 23/12/2026.

## Como ele prova que a lista está completa

| Fonte | Prova |
|---|---|
| [Busca de pacotes do Debian](https://packages.debian.org/) | A página informa quantos pacotes achou, e a contagem precisa bater |
| [PubMed](https://pubmed.ncbi.nlm.nih.gov/) | A página informa o total e lista os ids que mostra, e as posições precisam ser exatamente as daquela página |
| [Hacker News](https://news.ycombinator.com/) | A página não tem total, mas numera as notícias: as posições precisam ser exatamente as 30 daquela página |

As outras regras valem para todas as fontes:

- **Um resultado ou erro.** Achar dois elementos para um campo é tão errado quanto não achar nenhum.
- **Nada desconhecido é pulado.** Um elemento fora da estrutura esperada encerra a extração.
- **Dois lugares precisam concordar.** Quando a página repete um valor, como o nome no texto e no link, os dois são comparados.
- **"Sem resultados" exige a mensagem do site.** Nunca é concluído porque nada foi encontrado.
- **A resposta precisa ser da pergunta feita.** O PubMed corrige a digitação e ignora palavras desconhecidas por conta própria. Busque "diabetis melitus treatment" e ele devolve 406.738 resultados de "diabetes mellitus treatment", então o veredito é `query_changed`.
- **Bug não é veredito.** Só uma página inesperada vira `layout_changed`; erro no código é lançado.

## Como usar

Precisa do Ruby 3.4 ou mais novo.

```bash
git clone https://github.com/Pauloh7/extract-verdict.git
cd extract-verdict
bundle install
bundle exec ruby exe/extract-verdict debian nokogiri
bundle exec ruby exe/extract-verdict pubmed "web scraping" --page 2
bundle exec ruby exe/extract-verdict hacker-news
```

O código de saída acompanha o veredito, então um script pode parar em tudo que não for `complete` ou `empty`.

Para incluir uma fonte, crie uma subclasse de [`Extractor`](lib/extract_verdict/extractor.rb), implemente `extract` e a inclua em [`Sources`](lib/extract_verdict/sources.rb).

## Quando um site muda

1. **A mudança é percebida.** Todo dia, [um workflow](.github/workflows/daily-check.yml) faz 7 buscas reais com resposta conhecida, incluindo "sem resultados" e mensagens de erro. Se uma delas muda, ele abre uma issue com o motivo.
2. **A página é guardada.** A página que falhou fica anexada à execução. No seu computador, `--save-failed PASTA` faz o mesmo.
3. **Ela vira teste.** Leia a página salva com `--file`, corrija o extrator e mova a página para `test/fixtures`.

Uma página que não pôde ser baixada faz a execução falhar, mas não abre issue, porque não diz nada sobre o layout.

## Testes

```bash
bundle exec rake        # testes
bundle exec rake bench  # as 21.029 mudanças, cerca de 2 minutos em 12 núcleos
```

O RuboCop é opcional, porque no Windows ele precisa de um compilador: `bundle config set --local with lint`, `bundle install` e `bundle exec rubocop`.

## Limites

- Ele percebe mudanças na estrutura. Se o site publicar um valor errado no lugar certo, o valor é devolvido como está.
- Debian: só buscas por nome de pacote em uma única versão (suite). Com várias, a página não diz quantas entradas cada pacote deveria ter, então não há com o que conferir.
- Hacker News: página com menos de 30 notícias é sempre `partial`, porque a última página e uma página cortada são iguais. A regra dos anúncios de vaga foi testada em uma página editada, já que nenhuma das páginas salvas tinha um.
- PubMed: uma busca com um único resultado é redirecionada para o artigo, que é outro tipo de página, então termina como erro de download. Para grandes volumes, use a [API oficial](https://www.ncbi.nlm.nih.gov/books/NBK25501/).
- Lê uma página por chamada e não navega pelo site. Os três sites permitem essas páginas no `robots.txt`; o Hacker News pede 30 segundos entre acessos, e o PubMed, 1.

Os nomes de usuário da página salva do Hacker News foram trocados. As páginas do PubMed foram reduzidas à caixa de busca e aos resultados, sem os trechos dos resumos.

## Licença

[MIT](LICENSE)
