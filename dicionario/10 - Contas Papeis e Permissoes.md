# Dicionário de dados: Contas, papéis e permissões

## Conta de acesso: `conta_acesso`

Ligação entre a pessoa e sua identidade autenticada no Supabase Auth.

- Identificador (`id`): `uuid`, obrigatório, sem padrão. UUID da identidade autenticada em `auth.users`; liga o login aos dados da pessoa. PK e FK → `auth.users.id`.
- Identificador de pessoa (`pessoa_id`): `bigint`, obrigatório, sem padrão. Pessoa proprietária. FK → `pessoa.id`; UNIQUE.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Habilitação na plataforma. CHECK `ativa`, `bloqueada`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

## Papel: `papel`

Conjunto de responsabilidades e permissões criado pela rede ou por escola para um público e escopo.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de papel. PK.
- Nome (`nome`): `text`, obrigatório, sem padrão. Nome exibido. Texto não vazio; nome único na rede ou escola criadora.
- Origem (`origem`): `text`, obrigatório, sem padrão. Entidade que mantém o papel: rede ou escola. Origem e escopo têm significados diferentes. CHECK `rede`, `escola`.
- Identificador de rede de ensino (`rede_ensino_id`): `bigint`, opcional, sem padrão. Rede mantenedora do papel central; nula para papéis criados pela escola. FK → `rede_ensino.id`; exigida se origem = rede.
- Identificador da escola criadora (`escola_criadora_id`): `bigint`, opcional, sem padrão. Unidade criadora. FK → `escola.id`; exigida se origem = escola.
- Escopo (`escopo`): `text`, obrigatório, sem padrão. Contexto permitido para a concessão do papel: rede, escola ou projeto. CHECK `rede`, `escola`, `projeto`.
- Público (`publico`): `text`, obrigatório, sem padrão. Perfil elegível para receber o papel: aluno ou profissional. CHECK `aluno`, `profissional`.
- Descrição (`descricao`): `text`, opcional, sem padrão. Finalidade institucional.
- Situação (`situacao`): `text`, obrigatório, padrão `ativo`. Disponibilidade para novas concessões. CHECK `ativo`, `inativo`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Nome único por rede criadora; nome único por escola criadora para papéis escolares.
- Papéis da rede exigem `rede_ensino_id` e não usam `escola_criadora_id`; papéis escolares fazem o inverso.

## Permissão: `permissao`

Ação identificada por código estável que pode ser concedida a um papel.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de permissão. PK.
- Código (`codigo`): `text`, obrigatório, sem padrão. Ação estável, como `atividade.corrigir`. UNIQUE; texto não vazio.
- Descrição (`descricao`): `text`, obrigatório, sem padrão. Explicação da ação. Texto não vazio.
- Categoria (`categoria`): `text`, obrigatório, sem padrão. Agrupamento administrativo. Texto não vazio.
- Concedível à escola (`concessivel_escola`): `boolean`, obrigatório, padrão `false`. Pode entrar em papel criado pela escola.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.

## Permissão do papel: `papel_permissao`

Concessão temporal de uma permissão a um papel.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de permissão do papel. PK.
- Identificador de papel (`papel_id`): `bigint`, obrigatório, sem padrão. Papel autorizado. FK → `papel.id`.
- Identificador de permissão (`permissao_id`): `bigint`, obrigatório, sem padrão. Ação concedida. FK → `permissao.id`.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Primeiro dia em que a permissão integra o papel.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Último dia de vigência da permissão no papel; nulo enquanto aberta. CHECK ≥ `data_inicio`.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.

**Restrições da relação**

- O mesmo par de papel e permissão não possui períodos sobrepostos.

## Atribuição de papel: `atribuicao_papel`

Concessão temporal de um papel a uma conta em contexto de rede, escola ou projeto.

- Identificador (`id`): `bigint identity`, obrigatório, gerado por identidade. Chave interna de atribuição de papel. PK.
- Identificador de conta de acesso (`conta_acesso_id`): `uuid`, obrigatório, sem padrão. Titular da permissão. FK → `conta_acesso.id`.
- Identificador de papel (`papel_id`): `bigint`, obrigatório, sem padrão. Papel concedido. FK → `papel.id`.
- Identificador de escola (`escola_id`): `bigint`, opcional, sem padrão. Escola da concessão de escopo escolar. Fica nula para papéis de rede ou de projeto. FK → `escola.id`; nula em escopo de rede ou projeto.
- Identificador de projeto escolar (`projeto_escolar_id`): `bigint`, opcional, sem padrão. Projeto da concessão de escopo de projeto. Sua escola é obtida pela relação `projeto_escolar`. FK → `projeto_escolar.id`; nula em escopo de rede ou escola.
- Data de início (`data_inicio`): `date`, obrigatório, sem padrão. Início de vigência.
- Data de término (`data_termino`): `date`, opcional, sem padrão. Último dia de vigência. CHECK ≥ `data_inicio`.
- Situação (`situacao`): `text`, obrigatório, padrão `ativa`. Ciclo administrativo. CHECK `ativa`, `encerrada`.
- Motivo do encerramento (`motivo_encerramento`): `text`, opcional, sem padrão. Razão da retirada. obrigatório se encerrada.
- Criado em (`criado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora de criação do registro.
- Atualizado em (`atualizado_em`): `timestamptz`, obrigatório, padrão `now()`. Data e hora da última alteração.

**Restrições da relação**

- Contexto exclusivo: rede sem FK, escola só com `escola_id`, projeto só com `projeto_escolar_id`.
- O mesmo papel não é atribuído duas vezes à conta, contexto e período sobrepostos.
- Em escopo de projeto, a escola é obtida de `projeto_escolar.escola_id`; encerramento do vínculo escolar revoga as atribuições dependentes.
