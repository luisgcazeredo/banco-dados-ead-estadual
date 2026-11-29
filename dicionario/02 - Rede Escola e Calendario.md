# Dicionário de dados: Rede, escolas e calendário

## Rede de ensino: `rede_ensino`

Órgão mantenedor que organiza escolas, anos letivos e o catálogo de componentes curriculares.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de rede de ensino. PK.
- Nome (`nome`): `text`, obrigatório, sem padrão. Nome oficial da rede. Texto não vazio.
- Sigla (`sigla`): `text`, obrigatório, sem padrão. Abreviação oficial ou administrativa da rede; usada em identificação e relatórios. UNIQUE; texto não vazio.
- Unidade federativa (`unidade_federativa`): `text`, obrigatório, sem padrão. UF mantida pela rede. CHECK: duas letras maiúsculas.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Indica se o cadastro está ativo. CHECK `ativa`, `inativa`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Escola: `escola`

Unidade escolar da rede, identificada oficialmente pelo código INEP e por seu endereço.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de escola. PK.
- Identificador de rede de ensino (`rede_ensino_id`): `bigint`, obrigatório, sem padrão. Rede mantenedora. FK → `rede_ensino.id`.
- Código INEP (`codigo_inep`): `text`, obrigatório, sem padrão. Código oficial da unidade escolar no INEP; identifica a escola independentemente de seu nome. UNIQUE; texto não vazio.
- Nome (`nome`): `text`, obrigatório, sem padrão. Nome oficial. Texto não vazio.
- Logradouro (`logradouro`): `text`, obrigatório, sem padrão. Nome da via ou referência de endereço da unidade escolar. Texto não vazio.
- Número (`numero`): `text`, opcional, sem padrão. Aceita números, letras ou `s/n`.
- Complemento (`complemento`): `text`, opcional, sem padrão. Complemento do endereço.
- Bairro (`bairro`): `text`, obrigatório, sem padrão. Bairro ou localidade do endereço da escola. Texto não vazio.
- Município (`municipio`): `text`, obrigatório, sem padrão. Município onde a unidade escolar está localizada. Texto não vazio.
- CEP (`cep`): `text`, obrigatório, sem padrão. CEP sem pontuação. CHECK: oito dígitos.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Indica se o cadastro está ativo. CHECK `ativa`, `inativa`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Ano letivo: `ano_letivo`

Referência anual definida pela rede para turmas, matrículas, calendários e projetos.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de ano letivo. PK.
- Identificador de rede de ensino (`rede_ensino_id`): `bigint`, obrigatório, sem padrão. Rede de referência. FK → `rede_ensino.id`.
- Ano (`ano`): `smallint`, obrigatório, sem padrão. Ano civil de referência. UNIQUE (`rede_ensino_id`, `ano`).
- Descrição (`descricao`): `text`, opcional, sem padrão. Observação administrativa.
- Situação (`situacao`): `text`, obrigatório, sem padrão. Ciclo administrativo. CHECK `planejado`, `ativo`, `encerrado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`rede_ensino_id`, `ano`).

## Calendário escolar: `calendario_escolar`

Versão do calendário de uma escola em determinado ano letivo; preserva revisões anteriores.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de calendário escolar. PK.
- Identificador de escola (`escola_id`): `bigint`, obrigatório, sem padrão. Escola proprietária. FK → `escola.id`.
- Identificador do ano letivo (`ano_letivo_id`): `bigint`, obrigatório, sem padrão. Ano de referência. FK → `ano_letivo.id`.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Primeiro dia previsto de vigência desta versão do calendário da escola.
- Data de fim (`data_fim`): `date`, obrigatório, sem padrão. Último dia previsto de vigência desta versão do calendário da escola. CHECK ≥ `data_inicio`.
- Versão (`versao`): `smallint`, obrigatório, padrão `1`. Número da versão. CHECK > 0.
- Situação (`situacao`): `text`, obrigatório, sem padrão. Estado da versão. CHECK `rascunho`, `ativo`, `arquivado`.
- Observação (`observacao`): `text`, opcional, sem padrão. Justificativa ou nota da versão.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`escola_id`, `ano_letivo_id`, `versao`).
- Índice único parcial: no máximo uma versão `ativa` por escola e ano letivo.
- Escola e ano letivo pertencem à mesma rede.

## Evento do calendário: `evento_calendario`

Ocorrência datada do calendário escolar, como feriado, avaliação ou reunião.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de evento do calendário. PK.
- Identificador de calendário escolar (`calendario_escolar_id`): `bigint`, obrigatório, sem padrão. Calendário proprietário. FK → `calendario_escolar.id`.
- Título (`titulo`): `text`, obrigatório, sem padrão. Nome do evento. Texto não vazio.
- Descrição (`descricao`): `text`, opcional, sem padrão. Detalhes do evento.
- Tipo (`tipo`): `text`, obrigatório, sem padrão. Classifica a natureza do evento dentro do calendário escolar. CHECK: `dia_letivo`, `feriado`, `recesso`, `avaliacao`, `reuniao`, `evento_escolar`, `outro`.
- Início em (`inicio_em`): `timestamptz`, obrigatório, sem padrão. Início do evento.
- Fim em (`fim_em`): `timestamptz`, obrigatório, sem padrão. Término do evento. CHECK ≥ `inicio_em`.
- Dia letivo (`dia_letivo`): `boolean`, obrigatório, padrão `false`. Indica se o evento integra a contagem de dias letivos; deve ser coerente com seu tipo. CHECK coerente com `tipo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- `tipo = dia_letivo` exige `dia_letivo = true`; `feriado` e `recesso` exigem `false`. Nos outros tipos, a escola define a contagem letiva.
