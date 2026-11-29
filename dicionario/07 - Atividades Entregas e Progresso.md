# Dicionário de dados: Atividades, entregas e progresso

## Participação no ambiente: `participacao_ambiente`

Ligação do aluno ao conteúdo EAD por enturmação regular ou por participação em projeto.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de participação no ambiente. PK.
- Identificador de ambiente de aprendizagem (`ambiente_aprendizagem_id`): `bigint`, obrigatório, sem padrão. Ambiente acessado. FK → `ambiente_aprendizagem.id`.
- Identificador de enturmação (`enturmacao_id`): `bigint`, opcional, sem padrão. Enturmação que dá acesso ao ambiente regular; nula para participação originada em projeto. FK → `enturmacao.id`; UNIQUE com ambiente.
- Identificador de participação no projeto (`participacao_projeto_id`): `bigint`, opcional, sem padrão. Participação no projeto que dá acesso ao ambiente do projeto; nula no ensino regular. FK → `participacao_projeto.id`; UNIQUE com ambiente.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.

**Restrições da relação**

- Exatamente uma origem: `enturmacao_id` ou `participacao_projeto_id`.
- UNIQUE (`ambiente_aprendizagem_id`, `enturmacao_id`) e UNIQUE (`ambiente_aprendizagem_id`, `participacao_projeto_id`).

## Atividade: `atividade`

Tarefa do ambiente com prazo de entrega, podendo ser avaliativa ou não.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de atividade. PK.
- Identificador de ambiente de aprendizagem (`ambiente_aprendizagem_id`): `bigint`, obrigatório, sem padrão. Proprietário obrigatório. FK → `ambiente_aprendizagem.id`.
- Identificador de aula EAD (`aula_id`): `bigint`, opcional, sem padrão. Aula EAD opcional à qual a tarefa se relaciona; quando informada, pertence ao mesmo ambiente. FK composta (`aula_id`, `ambiente_aprendizagem_id`) → `aula(id, ambiente_aprendizagem_id)`.
- Título (`titulo`): `text`, obrigatório, sem padrão. Enunciado breve. Texto não vazio.
- Descrição (`descricao`): `text`, opcional, sem padrão. Instruções detalhadas.
- Prazo de entrega (`prazo_entrega`): `timestamptz`, obrigatório, sem padrão. Instante limite de envio da atividade, incluindo fuso horário.
- Aceita atraso (`aceita_atraso`): `boolean`, obrigatório, padrão `false`. Indica se a atividade aceita primeiro envio após o prazo; edição posterior segue a regra de reabertura.
- Avaliativa (`avaliativa`): `boolean`, obrigatório, padrão `false`. Permite atribuição de nota.
- Valor máximo (`valor_maximo`): `numeric(7,2)`, opcional, sem padrão. Escala positiva de pontuação da atividade avaliativa; permanece nula nas não avaliativas. > 0 somente se avaliativa; nulo caso contrário.
- Situação (`situacao`): `text`, obrigatório, padrão `rascunho`. Disponibilidade. CHECK `rascunho`, `publicada`, `arquivada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Entrega: `entrega`

Resposta única de uma participação a uma atividade, com texto e/ou anexos.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de entrega. PK.
- Identificador de atividade (`atividade_id`): `bigint`, obrigatório, sem padrão. Atividade respondida. FK → `atividade.id`.
- Identificador de participação no ambiente (`participacao_ambiente_id`): `bigint`, obrigatório, sem padrão. Aluno participante. FK → `participacao_ambiente.id`.
- Texto (`texto`): `text`, opcional, sem padrão. Resposta escrita opcional.
- Primeiro envio em (`primeiro_envio_em`): `timestamptz`, obrigatório, sem padrão. Instante real do primeiro envio, preservado mesmo quando o aluno edita a mesma entrega.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.
- Reaberta até (`reaberta_ate`): `timestamptz`, opcional, sem padrão. Limite individual de edição após o prazo original, concedido explicitamente. > prazo quando informada.
- Nota (`nota`): `numeric(7,2)`, opcional, sem padrão. Nota da correção, permitida apenas em atividade avaliativa e limitada ao valor máximo. 0 a valor máximo da atividade.
- Devolutiva (`devolutiva`): `text`, opcional, sem padrão. Retorno do professor.
- Situação da correção (`situacao_correcao`): `text`, obrigatório, padrão `pendente`. Andamento da avaliação. CHECK `pendente`, `corrigida`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.

**Restrições da relação**

- UNIQUE (`atividade_id`, `participacao_ambiente_id`).
- Atividade e participação devem pertencer ao mesmo ambiente; texto ou anexo é obrigatório ao concluir a entrega.

## Anexo da entrega: `anexo_entrega`

Metadados de um arquivo associado a uma entrega; o binário fica no armazenamento.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de anexo da entrega. PK.
- Identificador de entrega (`entrega_id`): `bigint`, obrigatório, sem padrão. Resposta proprietária. FK → `entrega.id`.
- Nome do arquivo (`nome_arquivo`): `text`, obrigatório, sem padrão. Nome apresentado. Texto não vazio.
- Tipo MIME (`tipo_mime`): `text`, obrigatório, sem padrão. Formato declarado. Texto não vazio.
- Tamanho em bytes (`tamanho_bytes`): `bigint`, obrigatório, sem padrão. Tamanho informado. CHECK > 0.
- Caminho de armazenamento (`caminho_armazenamento`): `text`, obrigatório, sem padrão. Chave do objeto no Storage. Texto não vazio.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.

## Progresso na aula: `progresso_aula`

Estado individual de avanço em aula EAD, distinto da frequência escolar.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de progresso na aula. PK.
- Identificador de aula EAD (`aula_id`): `bigint`, obrigatório, sem padrão. Aula acompanhada. FK → `aula.id`.
- Identificador de participação no ambiente (`participacao_ambiente_id`): `bigint`, obrigatório, sem padrão. Aluno participante. FK → `participacao_ambiente.id`.
- Situação (`situacao`): `text`, obrigatório, padrão `nao_iniciada`. Estado do avanço individual no conteúdo EAD; não representa presença na aula realizada. CHECK `nao_iniciada`, `em_andamento`, `concluida`.
- Percentual (`percentual`): `numeric(5,2)`, opcional, sem padrão. Percentual opcional de avanço entre zero e cem; conclusão exige cem por cento. CHECK entre 0 e 100.
- Iniciada em (`iniciada_em`): `timestamptz`, opcional, sem padrão. Primeiro acesso registrado. exigida após início.
- Concluída em (`concluida_em`): `timestamptz`, opcional, sem padrão. Conclusão. exigida se concluída.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`aula_id`, `participacao_ambiente_id`).
- Aula e participação devem pertencer ao mesmo ambiente.
