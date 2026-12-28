# Pickfew: design do rebranding do RB Swipe

Data: 28/12/2026

## Por que

O RB Swipe é um limpador de galeria que nunca foi terminado. A ideia é transformar ele num app pago por assinatura, que gere renda recorrente na App Store e no Google Play. A referência de mercado é o Cleanup (Codeway, 172 mil avaliações no Brasil) e o Cleaner Kit (BP Mobile).

A promessa do Pickfew: liberar espaço no celular sem perder nenhuma memória que importa.

## Objetivos

- Liberar espaço de verdade, mostrando números honestos do aparelho.
- Ser leve: não travar, não esquentar o celular, mostrar fotos nítidas de primeira.
- Nunca dar a sensação de que apagou foto sem querer.
- Assinatura que a pessoa entende e não se sente enganada.

## Fora do escopo agora

- Limpar contatos, calendário, e-mail.
- Cofre de fotos escondidas.
- Comprimir fotos (fica para a segunda versão).
- Fotos similares (não idênticas): segunda versão.

## O que seria um fracasso mesmo funcionando

- O app fechar ou não abrir (o Swipewipe mostrou "não consegue abrir os seus dados").
- Texto de tradução cru na tela (o Tidy mostrou as chaves).
- Celular esquentando durante a análise (o Cleanup esquentou).
- Fotos abrindo borradas e só depois ficando nítidas.
- Números inflados ("609 GB para limpar" num aparelho de 255 GB).
- Paywall com X escondido ou plano "melhor valor" que é o mais caro.

## Marca

- Nome: Pickfew. Na loja: "Pickfew: Limpar Fotos e Espaço".
- Ícone: cartões brancos empilhados no fundo laranja, o de cima inclinado (`kept-icon-1024.png` e `kept-icon.svg` nesta pasta, o nome do arquivo é do nome antigo).
- Cor: laranja. App claro, com cara de app nativo do iOS. Sem fonte serifada, sem roxo, sem efeito de vidro.

## Caminhos considerados

1. Refazer o visual e as partes fracas em cima do código do RB Swipe. Aproveita a leitura da galeria, a lista de fotos mantidas no banco local, o swipe, as notificações e o RevenueCat que já existem. **Escolhido.**
2. Começar um app novo do zero. Mais limpo, mas joga fora uns 7.600 linhas que funcionam e atrasa o lançamento.
3. Manter o swipe como tela principal, como o RB Swipe é hoje. Descartado pelos donos: o swipe foi uma moda copiada, e os líderes do mercado organizam por categoria.

## Telas e comportamento

### Boas-vindas
- Mostra o armazenamento real do aparelho num desenho de iPhone, com a barra no estilo dos Ajustes (ideia do Cleaner Kit, com os números reais como no Cleanup).
- Título e botão "Iniciar limpeza" em laranja. Fundo claro (escolha padrão, pode mudar).
- Não pede notificação aqui.

### Início
- No topo: GB usados do aparelho, barra colorida e legenda por categoria.
- Blocos grandes com foto real da própria galeria para as categorias que mais liberam espaço, cada bloco com uma foto diferente.
- Lista compacta (ícone, tamanho, seta) para as categorias menores. Categoria vazia mostra "Tudo limpo".
- "Neste dia" com as fotos da mesma data em anos anteriores.
- No fim, cartão opcional do swipe ("Revisar fotos uma a uma").
- Dica no primeiro uso: "Toque numa categoria para liberar espaço", sem cobrir as fotos.

Categorias da primeira versão: duplicadas exatas, borradas, prints, vídeos grandes, gravações de tela, Live Photos (para virar foto normal), vídeos para comprimir.

### Primeira vez em cada categoria
Tela curta explicando o que é, com um exemplo e o botão "Vamos" (ideia do Cleanup).

### Dentro da categoria
- Grade com seleção. Só cópias exatas vêm marcadas, mantendo a melhor versão (maior resolução, favoritada ou editada).
- Favoritas, fotos em álbuns e fotos marcadas como "manter" nunca são sugeridas.
- Botão de revisão mostra o total ("32 fotos, 1,4 GB") antes de confirmar.

### Depois de apagar
- O iOS pede confirmação e manda para "Apagados recentemente" (30 dias). O app avisa que dá para recuperar.
- Tela final com quanto foi liberado e o botão "Liberar agora", que explica como esvaziar "Apagados recentemente", porque nenhum app consegue fazer isso sozinho.

### Live Photo para foto normal e comprimir vídeo
- A foto ou o vídeo continuam. Cria uma versão nova (sem o vídeo da Live Photo, ou o vídeo menor), copia data e local, coloca nos mesmos álbuns e manda a original para "Apagados recentemente".
- Antes, mostra a economia de cada item.

### Swipe
Ferramenta opcional no fim da início. Botões "Manter" e "Arquivar" com texto, desfazer no meio, data e tamanho na foto. As arquivadas só são apagadas no fim, de uma vez, depois da revisão.

### Continuar onde parou
Pop-up "Continuar onde você parou?" com a posição salva a cada lote revisado.

### Notificações
Pedido só depois da primeira limpeza, com uma tela nossa explicando antes ("Quer que eu te avise quando a galeria encher e quando tiver memórias do dia?"). Se a pessoa disser não na nossa tela, o pedido do iOS não é gasto.

### Assinatura
- Paywall depois de a pessoa ver o espaço encontrado, com o número honesto.
- X visível desde o primeiro segundo, área de toque de 44 pontos.
- Planos: semanal com teste grátis e anual. "Melhor valor" no anual, que é o mais barato por semana. Total cobrado na mesma linha, sem letra miúda.
- Linha do tempo do teste grátis e "Pagamento seguro pela App Store · Cancele quando quiser".
- Oferta de saída com prazo real, pelas ofertas promocionais do RevenueCat.
- Preços definidos depois, com a skill de monetização.

## Técnico (decisões já tomadas)

- Duplicadas pelo conteúdo: hash da imagem em miniatura (dHash), calculado fora da tela principal, guardado no banco local e feito só para fotos novas. Substitui a regra atual de "mesmo tamanho em 10 segundos", que gerava falsos positivos.
- Análise leve: só miniaturas que já estão no aparelho, nunca baixar do iCloud, lotes com pausa, para quando o app vai para segundo plano e quando o iPhone avisa que está esquentando, resultados guardados.
- Fotos nítidas: carregar no tamanho exato da célula vezes a densidade da tela, fundo cinza com fade no lugar da miniatura borrada de 50 px, pré-carregar as próximas, tela cheia no tamanho da tela e não 4000 px.
- Tradução em todos os idiomas, com um teste que falha se faltar texto em algum idioma.
- A correção de inicialização com banco indisponível (commit 958bda2, branch worktree-fix-startup-disk-full) entra antes.

## Para quem for construir decidir

- Organização dos arquivos e dos widgets, seguindo o CLAUDE.md do projeto.
- Ordem exata das categorias pequenas na lista.
- Textos finais das telas, desde que curtos e sem cara de IA.

## Pendências fora do código

- Registrar pickfew.app (livre em 28/12/2026) e conferir o INPI e o Instagram.
- Risco aceito: existe um limpador pequeno chamado "Keepfew" no Google Play.
