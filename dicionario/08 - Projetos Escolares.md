# Dicionário de dados: Projetos escolares

## Projeto escolar: `projeto_escolar`

Iniciativa pedagógica de uma escola e ano letivo que pode reunir alunos de turmas e anos escolares diferentes.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de projeto escolar. PK.
- Identificador de escola (`escola_id`): `bigint`, obrigatório, sem padrão. Escola responsável. FK → `escola.id`.
- Identificador do ano letivo (`ano_letivo_id`): `bigint`, obrigatório, sem padrão. Ano de referência do projeto; alunos participantes podem estar em anos escolares diferentes dentro desse ano letivo. FK → `ano_letivo.id`.
- Nome (`nome`): `text`, obrigatório, sem padrão. Identificação local. texto não vazio; UNIQUE com escola e ano.
- Descrição (`descricao`): `text`, opcional, sem padrão. Objetivos e proposta.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Início previsto.
- Data de término (`data_termino`): `date`, obrigatório, sem padrão. Fim previsto. CHECK ≥ `data_inicio`.
- Situação (`situacao`): `text`, obrigatório, padrão `planejado`. Ciclo do projeto. CHECK `planejado`, `ativo`, `encerrado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`escola_id`, `ano_letivo_id`, `nome`).
- Escola e ano letivo pertencem à mesma rede.

## Participação no projeto: `participacao_projeto`

Período de participação de uma matrícula escolar em um projeto.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de participação no projeto. PK.
- Identificador de projeto escolar (`projeto_escolar_id`): `bigint`, obrigatório, sem padrão. Projeto recebido. FK → `projeto_escolar.id`.
- Identificador de matrícula escolar (`matricula_escolar_id`): `bigint`, obrigatório, sem padrão. Matrícula anual do aluno participante, usada para conservar escola, ano e histórico de reingresso. FK → `matricula_escolar.id`.
- Data de entrada (`data_entrada`): `date`, obrigatório, sem padrão. Ingresso no projeto.
- Data de saída (`data_saida`): `date`, opcional, sem padrão. Saída do projeto. CHECK ≥ `data_entrada`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Vigência. CHECK `ativa`, `encerrada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`projeto_escolar_id`, `matricula_escolar_id`).
- Não pode haver duas participações ativas do mesmo aluno no mesmo projeto, inclusive após reingresso.

## Atuação no projeto: `atuacao_projeto`

Função e período de um profissional na equipe de um projeto escolar.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de atuação no projeto. PK.
- Identificador de projeto escolar (`projeto_escolar_id`): `bigint`, obrigatório, sem padrão. Projeto atendido. FK → `projeto_escolar.id`.
- Identificador de vínculo profissional (`vinculo_profissional_id`): `bigint`, obrigatório, sem padrão. Profissional vinculado à escola. FK → `vinculo_profissional.id`.
- Função (`funcao`): `text`, obrigatório, sem padrão. Papel na equipe. CHECK `responsavel`, `coordenador`, `colaborador`.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Entrada na equipe.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Saída; nula enquanto vigente. CHECK ≥ `data_inicio`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- A mesma função do mesmo profissional não possui períodos sobrepostos no projeto.
- Projeto ativo exige ao menos um responsável ou coordenador vigente.
