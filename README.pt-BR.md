# extract-verdict

[English](README.md) | **Português**

Uma biblioteca pequena em Ruby que transforma páginas de busca em JSON e diz se a lista é confiável.

A maioria dos scrapers falha em silêncio. O site muda o nome de uma classe, e o scraper continua devolvendo uma lista, só que menor ou com um campo faltando. Aqui toda extração termina com um veredito:

| Veredito | Significado |
|---|---|
| `complete` | A própria página confirma que todos os itens foram lidos |
| `empty` | O site disse, com as palavras dele, que não há resultados |
| `partial` | Os itens são válidos, mas a lista está cortada ou não dá para provar que está inteira |
| `refused` | O site respondeu com uma mensagem de erro, o que não é o mesmo que não ter resultados |
| `layout_changed` | A página não tem a estrutura esperada, então nenhum item é devolvido |

## Funciona?

O [`bench/run.rb`](bench/run.rb) pega 8 páginas salvas e estraga um ponto por vez: apaga, renomeia, move, duplica ou esvazia cada elemento, e corta o download a cada 1% da página. Depois conta os **erros silenciosos**: dados diferentes entregues sem nenhum aviso.

| | Mudanças | Erros silenciosos |
|---|---|---|
| extract-verdict | 9.669 | **1** |
| Um scraper comum para as mesmas páginas ([`bench/naive.rb`](bench/naive.rb)) | 9.669 | 4.798 |

Eu escrevi os dois, então a segunda linha ilustra o estilo comum; não é uma medição de outras bibliotecas.

O único erro silencioso não tem conserto: se o aviso do site de que "alguns resultados podem ter sido omitidos" some da página, nada mais nela mostra que a lista foi cortada.

Um scraper rígido também pode errar para o outro lado e recusar páginas boas. Buscas reais mostraram três estruturas que as minhas primeiras páginas salvas não tinham, e eu as incluí. Depois disso, 31 buscas com palavras novas, em 22/12/2026, não deram nenhum alarme falso.

## Como ele prova que a lista está completa

| Fonte | Prova |
|---|---|
| [Busca de pacotes do Debian](https://packages.debian.org/) | A página informa quantos pacotes achou, e a contagem precisa bater |
| [Hacker News](https://news.ycombinator.com/) | A página não tem total, mas numera as notícias: as posições precisam ser exatamente as 30 daquela página |

As outras regras valem para todas as fontes:

- **Um resultado ou erro.** Achar dois elementos para um campo é tão errado quanto não achar nenhum.
- **Nada desconhecido é pulado.** Um elemento fora da estrutura esperada encerra a extração.
- **Dois lugares precisam concordar.** Quando a página repete um valor, como o nome no texto e no link, os dois são comparados.
- **"Sem resultados" exige a mensagem do site.** Nunca é concluído porque nada foi encontrado.
- **Bug não é veredito.** Só uma página inesperada vira `layout_changed`; erro no código é lançado.

## Como usar

Precisa do Ruby 3.4 ou mais novo.

```bash
git clone https://github.com/Pauloh7/extract-verdict.git
cd extract-verdict
bundle install
bundle exec ruby exe/extract-verdict debian nokogiri
bundle exec ruby exe/extract-verdict hacker-news
```

O código de saída acompanha o veredito, então um script pode parar em tudo que não for `complete` ou `empty`.

Para incluir uma fonte, crie uma subclasse de [`Extractor`](lib/extract_verdict/extractor.rb) e implemente `extract`.

## Testes

```bash
bundle exec rake        # testes
bundle exec rake bench  # as 9.669 mudanças, cerca de 40 segundos em 12 núcleos
```

O RuboCop é opcional, porque no Windows ele precisa de um compilador: `bundle config set --local with lint`, `bundle install` e `bundle exec rubocop`.

## Limites

- Ele percebe mudanças na estrutura. Se o site publicar um valor errado no lugar certo, o valor é devolvido como está.
- Debian: só buscas por nome de pacote em uma única versão (suite). Com várias, a página não diz quantas entradas cada pacote deveria ter, então não há com o que conferir.
- Hacker News: página com menos de 30 notícias é sempre `partial`, porque a última página e uma página cortada são iguais. A regra dos anúncios de vaga foi testada em uma página editada, já que nenhuma das páginas salvas tinha um.
- Lê uma página por chamada e não navega pelo site. Os dois sites permitem essas páginas no `robots.txt`; o Hacker News pede 30 segundos entre acessos.

Os nomes de usuário da página salva do Hacker News foram trocados.

## Licença

[MIT](LICENSE)
