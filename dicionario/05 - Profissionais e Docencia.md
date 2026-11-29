# Dicionário de dados: Profissionais e docência

## Vínculo profissional: `vinculo_profissional`

Relação temporal de um profissional com uma escola, inclusive quando atua em mais de uma unidade.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de vínculo profissional. PK.
- Identificador de profissional (`profissional_id`): `bigint`, obrigatório, sem padrão. Profissional vinculado. FK → `profissional.id`.
- Identificador de escola (`escola_id`): `bigint`, obrigatório, sem padrão. Escola em que pode atuar. FK → `escola.id`.
- Número do vínculo (`numero_vinculo`): `text`, opcional, sem padrão. Matrícula funcional ou número de contrato na escola, quando o profissional possuir um. UNIQUE (`escola_id`, `numero_vinculo`) se informado.
- Tipo (`tipo`): `text`, obrigatório, sem padrão. Natureza do vínculo. CHECK `efetivo`, `temporario`, `terceirizado`, `voluntario`, `outro`.
- Descrição de outro tipo (`descricao_outro_tipo`): `text`, opcional, sem padrão. Tipo livre informado pela escola. obrigatória se tipo = `outro`; nula nos demais casos.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Início da validade.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Fim da validade. CHECK ≥ `data_inicio`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Estado operacional. CHECK `ativo`, `encerrado`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- `numero_vinculo` não se repete na escola quando informado.

## Atuação docente: `atuacao_docente`

Função e período de docência em um componente curricular de uma turma.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de atuação docente. PK.
- Identificador de vínculo profissional (`vinculo_profissional_id`): `bigint`, obrigatório, sem padrão. Profissional e escola da atuação. FK → `vinculo_profissional.id`.
- Identificador de componente da turma (`turma_componente_curricular_id`): `bigint`, obrigatório, sem padrão. Componente lecionado naquela turma. FK → `turma_componente_curricular.id`.
- Função (`funcao`): `text`, obrigatório, sem padrão. Função exercida no componente da turma durante o período: titular, tutor, auxiliar ou substituto. CHECK `titular`, `tutor`, `auxiliar`, `substituto`.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Início da atuação.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Fim da atuação; nula enquanto vigente. CHECK ≥ `data_inicio`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Períodos de titulares do mesmo componente da turma não se sobrepõem.
- O vínculo profissional deve pertencer à escola da turma.
