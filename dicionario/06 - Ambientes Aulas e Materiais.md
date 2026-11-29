# Dicionário de dados: Ambientes, aulas e materiais

## Ambiente de aprendizagem: `ambiente_aprendizagem`

Espaço de conteúdo EAD originado por um componente da turma ou por um projeto escolar.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de ambiente de aprendizagem. PK.
- Identificador de componente da turma (`turma_componente_curricular_id`): `bigint`, opcional, sem padrão. Origem regular. FK → `turma_componente_curricular.id`; UNIQUE quando informado.
- Identificador de projeto escolar (`projeto_escolar_id`): `bigint`, opcional, sem padrão. Origem de projeto. FK → `projeto_escolar.id`; UNIQUE quando informado.
- Situação (`situacao`): `text`, obrigatório, padrão `rascunho`. Disponibilidade do ambiente. CHECK `rascunho`, `publicado`, `arquivado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Exatamente uma origem: `turma_componente_curricular_id` ou `projeto_escolar_id`.
- Cada origem não nula é única.

## Módulo: `modulo`

Agrupamento opcional de aulas dentro de um ambiente de aprendizagem.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de módulo. PK.
- Identificador de ambiente de aprendizagem (`ambiente_aprendizagem_id`): `bigint`, obrigatório, sem padrão. Proprietário. FK → `ambiente_aprendizagem.id`.
- Título (`titulo`): `text`, obrigatório, sem padrão. Nome do módulo. Texto não vazio.
- Descrição (`descricao`): `text`, opcional, sem padrão. Apresentação.
- Ordem (`ordem`): `integer`, obrigatório, sem padrão. Sequência de exibição. CHECK > 0; UNIQUE no ambiente.
- Situação (`situacao`): `text`, obrigatório, padrão `rascunho`. Publicação. CHECK `rascunho`, `publicado`, `arquivado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`ambiente_aprendizagem_id`, `ordem`).
- Chave candidata (`id`, `ambiente_aprendizagem_id`) para a FK composta da aula.

## Aula EAD: `aula`

Conteúdo publicado no ambiente de aprendizagem, diretamente ou agrupado em módulo.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de aula ead. PK.
- Identificador de ambiente de aprendizagem (`ambiente_aprendizagem_id`): `bigint`, obrigatório, sem padrão. Origem pedagógica obrigatória. FK → `ambiente_aprendizagem.id`.
- Identificador de módulo (`modulo_id`): `bigint`, opcional, sem padrão. Módulo opcional que agrupa a aula; quando informado, pertence ao mesmo ambiente da aula. FK composta (`modulo_id`, `ambiente_aprendizagem_id`) → `modulo(id, ambiente_aprendizagem_id)`.
- Título (`titulo`): `text`, obrigatório, sem padrão. Título da aula. Texto não vazio.
- Descrição (`descricao`): `text`, opcional, sem padrão. Conteúdo e instruções.
- Ordem (`ordem`): `integer`, obrigatório, sem padrão. Sequência global de aulas. CHECK > 0; UNIQUE no ambiente.
- Situação (`situacao`): `text`, obrigatório, padrão `rascunho`. Publicação. CHECK `rascunho`, `publicada`, `arquivada`.
- Publicada em (`publicada_em`): `timestamptz`, opcional, sem padrão. Primeiro instante de publicação. exigida se publicada; preservada se já publicada e arquivada.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`ambiente_aprendizagem_id`, `ordem`).
- Chave candidata (`id`, `ambiente_aprendizagem_id`) para a FK composta da atividade.

## Material: `material`

Arquivo ou endereço externo disponibilizado em uma aula EAD.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de material. PK.
- Identificador de aula EAD (`aula_id`): `bigint`, obrigatório, sem padrão. Aula proprietária. FK → `aula.id`.
- Título (`titulo`): `text`, obrigatório, sem padrão. Rótulo exibido. Texto não vazio.
- Tipo (`tipo`): `text`, obrigatório, sem padrão. Forma de acesso ao material: arquivo armazenado ou link externo. CHECK `arquivo`, `link`.
- Nome do arquivo (`nome_arquivo`): `text`, opcional, sem padrão. Nome de apresentação do arquivo. não vazio para arquivo; nulo para link.
- Caminho de armazenamento (`caminho_armazenamento`): `text`, opcional, sem padrão. Chave do objeto no armazenamento para material do tipo arquivo; não contém o arquivo nem URL assinada. não vazio para arquivo; nulo para link.
- URL externa (`url_externa`): `text`, opcional, sem padrão. Endereço público ou institucional do material do tipo link, sem credenciais embutidas. não vazia para link; nula para arquivo.
- Ordem (`ordem`): `integer`, obrigatório, sem padrão. Sequência de exibição. CHECK > 0; UNIQUE na aula.
- Situação (`situacao`): `text`, obrigatório, padrão `rascunho`. Disponibilidade. CHECK `rascunho`, `publicado`, `arquivado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`aula_id`, `ordem`).
- Arquivo exige nome e caminho de armazenamento; link exige URL externa.
