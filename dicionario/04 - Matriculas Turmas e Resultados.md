# Dicionário de dados: Matrículas, turmas e resultados

## Turma: `turma`

Grupo regular de uma escola em um ano letivo, identificado por nome, ano escolar e turno.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de turma. PK.
- Identificador de escola (`escola_id`): `bigint`, obrigatório, sem padrão. Escola proprietária. FK → `escola.id`.
- Identificador do ano letivo (`ano_letivo_id`): `bigint`, obrigatório, sem padrão. Ano de referência. FK → `ano_letivo.id`.
- Nome (`nome`): `text`, obrigatório, sem padrão. Identificação local, como `7º A`. UNIQUE (`escola_id`, `ano_letivo_id`, `nome`); texto não vazio.
- Ano escolar (`ano_escolar`): `smallint`, obrigatório, sem padrão. Ano escolar da turma no Ensino Fundamental II, de 6 a 9. CHECK entre 6 e 9.
- Turno (`turno`): `text`, obrigatório, sem padrão. Período principal de funcionamento da turma na escola. CHECK `manha`, `tarde`, `noite`, `integral`.
- Situação (`situacao`): `text`, obrigatório, padrão `planejada`. Ciclo da turma. CHECK `planejada`, `ativa`, `encerrada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`escola_id`, `ano_letivo_id`, `nome`).

## Matrícula escolar: `matricula_escolar`

Vínculo anual do aluno com uma escola, preservado mesmo se ocorrer troca de turma.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de matrícula escolar. PK.
- Identificador de aluno (`aluno_id`): `bigint`, obrigatório, sem padrão. Aluno matriculado. FK → `aluno.id`.
- Identificador de escola (`escola_id`): `bigint`, obrigatório, sem padrão. Escola do vínculo. FK → `escola.id`.
- Identificador do ano letivo (`ano_letivo_id`): `bigint`, obrigatório, sem padrão. Ano do vínculo. FK → `ano_letivo.id`.
- Número da matrícula (`numero_matricula`): `text`, obrigatório, sem padrão. Número administrativo da matrícula. UNIQUE (`escola_id`, `ano_letivo_id`, `numero_matricula`); texto não vazio.
- Data de entrada (`data_entrada`): `date`, obrigatório, sem padrão. Início do vínculo.
- Data de saída (`data_saida`): `date`, opcional, sem padrão. Término do vínculo. CHECK ≥ `data_entrada`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Estado administrativo do vínculo anual. `finalizada` indica término normal; `encerrada`, saída antecipada; não informa aprovação. CHECK `ativa`, `finalizada`, `encerrada`.
- Motivo do encerramento (`motivo_encerramento`): `text`, opcional, sem padrão. Motivo da saída antecipada. Transferência é um motivo, não um estado separado da matrícula. CHECK: `transferencia`, `abandono`, `cancelamento`, `falecimento`, `outro`.
- Descrição de outro motivo (`descricao_outro_motivo`): `text`, opcional, sem padrão. Motivo livre informado pela escola quando o código de encerramento for `outro`. obrigatória se motivo = `outro`; nula nos demais casos.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`escola_id`, `ano_letivo_id`, `numero_matricula`).
- Índice único parcial: no máximo uma matrícula `ativa` por aluno e ano letivo na rede.
- Situação `encerrada` exige motivo; `finalizada` representa término normal e não significa aprovação.

## Enturmação: `enturmacao`

Período em que uma matrícula escolar pertence a uma turma.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de enturmação. PK.
- Identificador de matrícula escolar (`matricula_escolar_id`): `bigint`, obrigatório, sem padrão. Matrícula enturmada. FK → `matricula_escolar.id`.
- Identificador de turma (`turma_id`): `bigint`, obrigatório, sem padrão. Turma recebida. FK → `turma.id`.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Entrada na turma.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Saída da turma. CHECK ≥ `data_inicio`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Estado do período. CHECK `ativa`, `encerrada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.
- Identificador de escola (apoio físico) (`escola_id`): `bigint`, obrigatório, sem padrão. Cópia controlada do contexto comum da matrícula e da turma para compor duas FKs. Não é atributo independente do negócio. FK composta com matrícula e turma.
- Identificador de ano letivo (apoio físico) (`ano_letivo_id`): `bigint`, obrigatório, sem padrão. Cópia controlada do ano comum da matrícula e da turma para compor duas FKs. Não é atributo independente do negócio. FK composta com matrícula e turma.

**Restrições da relação**

- Índice único parcial: no máximo uma enturmação `ativa` por matrícula.
- Os períodos de uma mesma matrícula, inclusive os históricos, não podem se sobrepor; a data final é inclusiva.
- Turma e matrícula pertencem à mesma escola e ao mesmo ano letivo.
- O modelo físico usa `escola_id` e `ano_letivo_id` como colunas de apoio nas FKs compostas de `enturmacao`; o modelo lógico deriva esses valores das relações apontadas. O banco impede divergência entre as duas cópias. A alternativa seria retirar as colunas e validar a coincidência por trigger, com maior lógica procedural e necessidade de proteção em alterações concorrentes.

## Componente curricular: `componente_curricular`

Disciplina ou eletiva do catálogo da rede, reutilizável em várias turmas.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de componente curricular. PK.
- Identificador de rede de ensino (`rede_ensino_id`): `bigint`, obrigatório, sem padrão. Catálogo proprietário. FK → `rede_ensino.id`.
- Código (`codigo`): `text`, obrigatório, sem padrão. Código estável do componente no catálogo da rede; permite reutilizar o componente em várias turmas. UNIQUE (`rede_ensino_id`, `codigo`); texto não vazio.
- Nome (`nome`): `text`, obrigatório, sem padrão. Denominação pedagógica do componente na rede, como Matemática. UNIQUE (`rede_ensino_id`, `nome`); texto não vazio.
- Descrição (`descricao`): `text`, opcional, sem padrão. Descrição pedagógica.
- Tipo (`tipo`): `text`, obrigatório, sem padrão. Natureza curricular. CHECK `obrigatorio`, `eletivo`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Disponibilidade no catálogo. CHECK `ativo`, `inativo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`rede_ensino_id`, `codigo`) e UNIQUE (`rede_ensino_id`, `nome`).

## Componente da turma: `turma_componente_curricular`

Ocorrência de um componente curricular em uma turma, com carga horária e situação próprias.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de componente da turma. PK.
- Identificador de turma (`turma_id`): `bigint`, obrigatório, sem padrão. Turma que desenvolve o componente. FK → `turma.id`.
- Identificador de componente curricular (`componente_curricular_id`): `bigint`, obrigatório, sem padrão. Componente do catálogo. FK → `componente_curricular.id`.
- Carga horária (`carga_horaria`): `numeric(6,2)`, obrigatório, sem padrão. Carga horária prevista para o componente naquela turma e ano letivo. CHECK > 0.
- Situação (`situacao`): `text`, obrigatório, padrão `planejado`. Estado da ocorrência. CHECK `planejado`, `ativo`, `encerrado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`turma_id`, `componente_curricular_id`).

## Resultado por componente: `resultado_componente`

Fechamento oficial do aluno em um componente curricular de sua matrícula.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de resultado por componente. PK.
- Identificador de matrícula escolar (`matricula_escolar_id`): `bigint`, obrigatório, sem padrão. Matrícula avaliada. FK → `matricula_escolar.id`.
- Identificador de componente curricular (`componente_curricular_id`): `bigint`, obrigatório, sem padrão. Componente avaliado. FK → `componente_curricular.id`.
- Resultado (`resultado`): `text`, obrigatório, sem padrão. Desfecho oficial do aluno neste componente e matrícula: aprovado ou reprovado. CHECK `aprovado`, `reprovado`.
- Nota final (`nota_final`): `numeric(7,2)`, obrigatório, sem padrão. Nota oficial final. CHECK ≥ 0 e ≤ `nota_maxima`.
- Nota máxima (`nota_maxima`): `numeric(7,2)`, obrigatório, padrão `10`. Escala utilizada pela escola. CHECK > 0.
- Frequência percentual (`frequencia_percentual`): `numeric(5,2)`, obrigatório, sem padrão. Frequência oficial no componente. CHECK entre 0 e 100.
- Fechado em (`fechado_em`): `timestamptz`, obrigatório, sem padrão. Instante do fechamento.
- Observação (`observacao`): `text`, opcional, sem padrão. Registro de conselho ou recuperação.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`matricula_escolar_id`, `componente_curricular_id`).
- O aluno precisa ter cursado o componente em alguma de suas enturmações.

## Resultado anual: `resultado_anual`

Fechamento geral da matrícula no ano letivo, separado da situação administrativa do vínculo.

- Identificador de matrícula escolar (`matricula_escolar_id`): `bigint`, obrigatório, sem padrão. Matrícula avaliada. PK e FK → `matricula_escolar.id`.
- Resultado (`resultado`): `text`, obrigatório, sem padrão. Desfecho oficial geral da matrícula no ano: aprovado ou reprovado. CHECK `aprovado`, `reprovado`.
- Concluinte da etapa (`concluinte_etapa`): `boolean`, obrigatório, padrão `false`. Indica conclusão do Ensino Fundamental II após aprovação no 9º ano.
- Fechado em (`fechado_em`): `timestamptz`, obrigatório, sem padrão. Instante do fechamento.
- Observação (`observacao`): `text`, opcional, sem padrão. Registro administrativo.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Existe somente após o fechamento normal da matrícula.
- `concluinte_etapa = true` exige aprovação e passagem pelo 9º ano.
