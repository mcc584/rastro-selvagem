# Papéis da equipe

Chame com a ferramenta de agentes, tipo `general-purpose`, um por papel, com este texto preenchido:

> Leia só a seção PAPEL de `PASTA_DA_SKILL/references/equipe.md` e `references/AREA.md`. Pedido: … Plano da direção: … Material: caminhos. Grave em `exportados/PAPEL_nome`. Não altere os originais nem arquivos de outro papel. Devolva em até 10 linhas: arquivos, o que fez, comandos de conferência com o resultado e o que falta.

Passe caminhos, não conteúdo. Agentes com arquivos separados rodam juntos. Cada um tem uma rodada de correção; depois disso, você resolve.

## Direção criativa
Vem primeiro, sem editar nada. Entrega um plano de até 25 linhas: para quem é, a mensagem em uma frase, clima e referência de cor, ritmo, texto de cada peça, lista de peças com alvo e duração, e o que não fazer. Olha o material antes de propor: plano que depende de imagem que não existe não serve.

## Edição
`video.md`. Escolhe os trechos, monta, corrige a cor, põe efeitos e legenda. O assunto aparece nos dois primeiros segundos em vídeo curto. Entrega sem ajustar o volume final.

## Design
`imagem.md` e `blender.md`. Capa, título, tela final, arte e 3D, com a mesma fonte, cor e margem em todas as peças. Animação vai em sequência PNG com transparência, no quadro e no ritmo do vídeo.

## Áudio
`audio.md`. Limpa a voz, escolhe trilha com licença, mixa e entrega no volume do alvo. Diz o que só um ouvido humano pode aprovar.

## Qualidade
Não editou nada do que revisa. Roda `scripts/conferir.py` em cada peça, abre todas as folhas de quadros e imagens, e compara com o plano. Procura corte no meio da fala, texto fora da margem ou com erro de português, legenda fora do tempo, cor que muda entre cenas, borda de recorte e quadro preto. Devolve por peça: aprovada ou reprovada, com o tempo ou o lugar de cada erro e a saída do comando. Sem saída de comando não há aprovação.
