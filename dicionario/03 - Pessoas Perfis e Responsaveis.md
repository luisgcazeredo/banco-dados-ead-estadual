# Dicionário de dados: Pessoas, perfis e responsáveis

## Pessoa: `pessoa`

Identidade civil ou social compartilhada pelos perfis acadêmicos e profissionais.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de pessoa. PK.
- Nome completo (`nome_completo`): `text`, obrigatório, sem padrão. Nome civil ou cadastral completo da pessoa, compartilhado por seus perfis. Texto não vazio.
- Data de nascimento (`data_nascimento`): `date`, obrigatório, sem padrão. Data civil de nascimento da pessoa, usada para identificação e regras escolares; não pode ser futura. regra: não pode estar no futuro.
- CPF (`cpf`): `text`, opcional, sem padrão. Número de CPF da pessoa, quando conhecido. Armazenado sem pontuação; é dado pessoal e não deve aparecer em exemplos públicos. UNIQUE parcial; CHECK com onze dígitos.
- E-mail principal (`email_principal`): `text`, opcional, sem padrão. Contato principal; não é credencial.
- Telefone principal (`telefone_principal`): `text`, opcional, sem padrão. Telefone com código de área.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Aluno: `aluno`

Perfil estudantil de uma pessoa, independente das matrículas anuais.

- Identificador (`id`): `bigint`, obrigatório, sem padrão. Chave interna de aluno. PK e FK → `pessoa.id`.
- Código do aluno (`codigo_aluno`): `text`, obrigatório, sem padrão. Código escolar do aluno na rede. UNIQUE.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Disponibilidade do perfil. CHECK `ativo`, `inativo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Profissional: `profissional`

Perfil de uma pessoa que pode manter vínculos de trabalho ou atuação com escolas.

- Identificador (`id`): `bigint`, obrigatório, sem padrão. Chave interna de profissional. PK e FK → `pessoa.id`.
- Registro funcional (`registro_funcional`): `text`, obrigatório, sem padrão. Identificação funcional na rede. UNIQUE.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Disponibilidade do perfil. CHECK `ativo`, `inativo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Responsável: `responsavel`

Perfil de pessoa que acompanha um aluno como familiar, tutor ou contato.

- Identificador (`id`): `bigint`, obrigatório, sem padrão. Chave interna de responsável. PK e FK → `pessoa.id`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Disponibilidade do perfil. CHECK `ativo`, `inativo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Responsabilidade pelo aluno: `responsabilidade_aluno`

Vínculo temporal entre aluno e responsável, com parentesco e condições de contato ou tutela.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de responsabilidade pelo aluno. PK.
- Identificador de aluno (`aluno_id`): `bigint`, obrigatório, sem padrão. Aluno acompanhado. FK → `aluno.id`.
- Identificador de responsável (`responsavel_id`): `bigint`, obrigatório, sem padrão. Pessoa responsável ou contato. FK → `responsavel.id`.
- Parentesco (`parentesco`): `text`, obrigatório, sem padrão. Tipo de relação familiar ou de tutela entre responsável e aluno. CHECK: `mae`, `pai`, `avo`, `irmao`, `tio`, `tutor`, `outro`.
- Descrição de outro parentesco (`descricao_outro_parentesco`): `text`, opcional, sem padrão. Descrição livre do parentesco. obrigatória quando parentesco = `outro`.
- Responsável legal (`responsavel_legal`): `boolean`, obrigatório, padrão `false`. Indica se a pessoa possui responsabilidade legal pelo aluno neste período.
- Contato principal (`contato_principal`): `boolean`, obrigatório, padrão `false`. Indica o contato prioritário do aluno durante a vigência do vínculo.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Início da responsabilidade registrada.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Término, quando houver. CHECK ≥ `data_inicio`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- No máximo um vínculo vigente por par aluno e responsável.
- No máximo um contato principal vigente por aluno.
- A pessoa responsável não pode ser a mesma pessoa do aluno nesse vínculo.
