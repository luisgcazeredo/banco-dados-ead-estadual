# Dicionário de dados: Frequência escolar

## Aula realizada: `aula_realizada`

Ocorrência escolar usada para controle de presença, com apoio EAD opcional.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de aula realizada. PK.
- Identificador de componente da turma (`turma_componente_curricular_id`): `bigint`, obrigatório, sem padrão. Componente da turma. FK → `turma_componente_curricular.id`.
- Identificador de aula EAD (`aula_id`): `bigint`, opcional, sem padrão. Conteúdo EAD que pode apoiar a ocorrência escolar; a frequência continua ligada ao componente da turma. FK → `aula.id`, com contexto validado.
- Data da aula (`data_aula`): `date`, obrigatório, sem padrão. Data local da escola.
- Hora de início (`hora_inicio`): `time`, obrigatório, sem padrão. Horário local previsto/realizado.
- Duração em minutos (`duracao_minutos`): `integer`, obrigatório, sem padrão. Duração da ocorrência escolar em minutos, usada como peso no cálculo operacional da frequência. CHECK > 0.
- Situação (`situacao`): `text`, obrigatório, padrão `prevista`. Ciclo da ocorrência. CHECK `prevista`, `realizada`, `cancelada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Somente ocorrências `realizadas` recebem frequência e integram o cálculo oficial.
- Quando há aula EAD associada, ela pertence ao mesmo componente da turma.

## Frequência do aluno: `frequencia_aluno`

Situação atual de presença de uma enturmação em uma aula realizada.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de frequência do aluno. PK.
- Identificador de aula realizada (`aula_realizada_id`): `bigint`, obrigatório, sem padrão. Ocorrência acompanhada. FK → `aula_realizada.id`.
- Identificador de enturmação (`enturmacao_id`): `bigint`, obrigatório, sem padrão. Aluno no período de turma. FK → `enturmacao.id`.
- Situação (`situacao`): `text`, obrigatório, sem padrão. Estado atual do lançamento: presente, falta ou falta justificada aceita pela escola. CHECK `presente`, `falta`, `falta_justificada`.
- Justificada em (`justificada_em`): `timestamptz`, opcional, sem padrão. Instante em que a escola aceitou a justificativa; é limpo se a situação deixar de ser falta justificada. exigida somente em `falta_justificada`.
- Registrada em (`registrada_em`): `timestamptz`, obrigatório, padrão `now()`. Primeiro lançamento.
- Atualizada em (`atualizada_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- UNIQUE (`aula_realizada_id`, `enturmacao_id`).
- Somente `falta` reduz o percentual; `falta_justificada` representa justificativa aceita.
- A enturmação deve incluir a data da aula realizada.

## Alteração de frequência: `alteracao_frequencia`

Evento de auditoria que registra lançamento ou correção de presença.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de alteração de frequência. PK.
- Identificador de frequência do aluno (`frequencia_aluno_id`): `bigint`, obrigatório, sem padrão. Lançamento alterado. FK → `frequencia_aluno.id`.
- Situação anterior (`situacao_anterior`): `text`, opcional, sem padrão. Estado existente antes do evento; nulo apenas no primeiro lançamento. nula só no lançamento inicial.
- Situação nova (`situacao_nova`): `text`, obrigatório, sem padrão. Estado da frequência após o lançamento ou correção. CHECK `presente`, `falta`, `falta_justificada`.
- Motivo (`motivo`): `text`, obrigatório, sem padrão. Razão administrativa do lançamento ou correção, sem detalhes clínicos desnecessários. Texto não vazio.
- Identificador de conta de acesso (`conta_acesso_id`): `uuid`, obrigatório, sem padrão. Autor da ação. FK → `conta_acesso.id`.
- Registrada em (`registrada_em`): `timestamptz`, obrigatório, padrão `now()`. Instante do evento.

**Restrições da relação**

- Histórico append-only: alterações da situação geram novo evento com autor, motivo e instante.
