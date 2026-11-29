# Modelo lógico: catálogo de relações

Este catálogo permite localizar as colunas das 39 relações do modelo lógico. Para cada uma, informa tipo, obrigatoriedade, PK, FK e restrições locais. A [parte descritiva do dicionário](../dicionario/01%20-%20Glossario%20e%20Convencoes.md) explica o significado dos atributos. Regras que comparam várias relações aparecem no [texto do modelo lógico](01%20-%20Modelo%20Logico%20e%20Normalizacao.md) e nas migrações.

## Rede, escolas e calendário

### `rede_ensino`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `nome` | `text` | Obrigatório; texto não vazio |
| `sigla` | `text` | Obrigatório; UNIQUE; texto não vazio |
| `unidade_federativa` | `text` | Obrigatório; CHECK com duas letras maiúsculas |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `inativa` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `escola`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `rede_ensino_id` | `bigint` | Obrigatório; FK → `rede_ensino.id` |
| `codigo_inep` | `text` | Obrigatório; UNIQUE; texto não vazio |
| `nome` | `text` | Obrigatório; texto não vazio |
| `logradouro` | `text` | Obrigatório; texto não vazio |
| `numero` | `text` | Opcional |
| `complemento` | `text` | Opcional |
| `bairro` | `text` | Obrigatório; texto não vazio |
| `municipio` | `text` | Obrigatório; texto não vazio |
| `cep` | `text` | Obrigatório; CHECK com oito dígitos |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `inativa` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `ano_letivo`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `rede_ensino_id` | `bigint` | Obrigatório; FK → `rede_ensino.id` |
| `ano` | `smallint` | Obrigatório; UNIQUE composto com rede |
| `descricao` | `text` | Opcional |
| `situacao` | `text` | Obrigatório; CHECK `planejado`, `ativo`, `encerrado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `calendario_escolar`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `escola_id` | `bigint` | Obrigatório; FK → `escola.id` |
| `ano_letivo_id` | `bigint` | Obrigatório; FK → `ano_letivo.id` |
| `data_inicio` | `date` | Obrigatório |
| `data_fim` | `date` | Obrigatório; CHECK ≥ `data_inicio` |
| `versao` | `smallint` | Obrigatório; DEFAULT `1`; CHECK > 0 |
| `situacao` | `text` | Obrigatório; CHECK `rascunho`, `ativo`, `arquivado` |
| `observacao` | `text` | Opcional |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `evento_calendario`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `calendario_escolar_id` | `bigint` | Obrigatório; FK → `calendario_escolar.id` |
| `titulo` | `text` | Obrigatório; texto não vazio |
| `descricao` | `text` | Opcional |
| `tipo` | `text` | Obrigatório; CHECK com tipos definidos |
| `inicio_em` | `timestamptz` | Obrigatório |
| `fim_em` | `timestamptz` | Obrigatório; CHECK ≥ `inicio_em` |
| `dia_letivo` | `boolean` | Obrigatório; DEFAULT `false`; CHECK coerente com `tipo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Pessoas e perfis

### `pessoa`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `nome_completo` | `text` | Obrigatório; texto não vazio |
| `data_nascimento` | `date` | Obrigatório; regra: não pode estar no futuro |
| `cpf` | `text` | Opcional; UNIQUE parcial; CHECK com onze dígitos |
| `email_principal` | `text` | Opcional |
| `telefone_principal` | `text` | Opcional |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `aluno`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint` | Obrigatório; PK e FK → `pessoa.id` |
| `codigo_aluno` | `text` | Obrigatório; UNIQUE |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `inativo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `profissional`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint` | Obrigatório; PK e FK → `pessoa.id` |
| `registro_funcional` | `text` | Obrigatório; UNIQUE |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `inativo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `responsavel`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint` | Obrigatório; PK e FK → `pessoa.id` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `inativo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `responsabilidade_aluno`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `aluno_id` | `bigint` | Obrigatório; FK → `aluno.id` |
| `responsavel_id` | `bigint` | Obrigatório; FK → `responsavel.id` |
| `parentesco` | `text` | Obrigatório; CHECK `mae`, `pai`, `avo`, `irmao`, `tio`, `tutor`, `outro` |
| `descricao_outro_parentesco` | `text` | Opcional; obrigatória quando parentesco = `outro` |
| `responsavel_legal` | `boolean` | Obrigatório; DEFAULT `false` |
| `contato_principal` | `boolean` | Obrigatório; DEFAULT `false` |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Turmas, matrículas e resultados

### `turma`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `escola_id` | `bigint` | Obrigatório; FK → `escola.id` |
| `ano_letivo_id` | `bigint` | Obrigatório; FK → `ano_letivo.id` |
| `nome` | `text` | Obrigatório; UNIQUE composto com escola e ano; texto não vazio |
| `ano_escolar` | `smallint` | Obrigatório; CHECK entre 6 e 9 |
| `turno` | `text` | Obrigatório; CHECK `manha`, `tarde`, `noite`, `integral` |
| `situacao` | `text` | Obrigatório; DEFAULT `planejada`; CHECK `planejada`, `ativa`, `encerrada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `matricula_escolar`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `aluno_id` | `bigint` | Obrigatório; FK → `aluno.id` |
| `escola_id` | `bigint` | Obrigatório; FK → `escola.id` |
| `ano_letivo_id` | `bigint` | Obrigatório; FK → `ano_letivo.id` |
| `numero_matricula` | `text` | Obrigatório; UNIQUE composto com escola e ano; texto não vazio |
| `data_entrada` | `date` | Obrigatório |
| `data_saida` | `date` | Opcional; CHECK ≥ `data_entrada` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `finalizada`, `encerrada` |
| `motivo_encerramento` | `text` | Opcional; CHECK com motivos definidos |
| `descricao_outro_motivo` | `text` | Opcional; obrigatória se motivo = `outro`; nula nos demais casos |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `enturmacao`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `matricula_escolar_id` | `bigint` | Obrigatório; FK → `matricula_escolar.id` |
| `turma_id` | `bigint` | Obrigatório; FK → `turma.id` |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `encerrada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `componente_curricular`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `rede_ensino_id` | `bigint` | Obrigatório; FK → `rede_ensino.id` |
| `codigo` | `text` | Obrigatório; UNIQUE composto com rede; texto não vazio |
| `nome` | `text` | Obrigatório; UNIQUE composto com rede; texto não vazio |
| `descricao` | `text` | Opcional |
| `tipo` | `text` | Obrigatório; CHECK `obrigatorio`, `eletivo` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `inativo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `turma_componente_curricular`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `turma_id` | `bigint` | Obrigatório; FK → `turma.id` |
| `componente_curricular_id` | `bigint` | Obrigatório; FK → `componente_curricular.id` |
| `carga_horaria` | `numeric(6,2)` | Obrigatório; CHECK > 0 |
| `situacao` | `text` | Obrigatório; DEFAULT `planejado`; CHECK `planejado`, `ativo`, `encerrado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `resultado_componente`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `matricula_escolar_id` | `bigint` | Obrigatório; FK → `matricula_escolar.id` |
| `componente_curricular_id` | `bigint` | Obrigatório; FK → `componente_curricular.id` |
| `resultado` | `text` | Obrigatório; CHECK `aprovado`, `reprovado` |
| `nota_final` | `numeric(7,2)` | Obrigatório; CHECK ≥ 0 e ≤ `nota_maxima` |
| `nota_maxima` | `numeric(7,2)` | Obrigatório; DEFAULT `10`; CHECK > 0 |
| `frequencia_percentual` | `numeric(5,2)` | Obrigatório; CHECK entre 0 e 100 |
| `fechado_em` | `timestamptz` | Obrigatório |
| `observacao` | `text` | Opcional |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `resultado_anual`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `matricula_escolar_id` | `bigint` | Obrigatório; PK e FK → `matricula_escolar.id` |
| `resultado` | `text` | Obrigatório; CHECK `aprovado`, `reprovado` |
| `concluinte_etapa` | `boolean` | Obrigatório; DEFAULT `false` |
| `fechado_em` | `timestamptz` | Obrigatório |
| `observacao` | `text` | Opcional |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Profissionais e docência

### `vinculo_profissional`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `profissional_id` | `bigint` | Obrigatório; FK → `profissional.id` |
| `escola_id` | `bigint` | Obrigatório; FK → `escola.id` |
| `numero_vinculo` | `text` | Opcional; UNIQUE na escola quando informado |
| `tipo` | `text` | Obrigatório; CHECK `efetivo`, `temporario`, `terceirizado`, `voluntario`, `outro` |
| `descricao_outro_tipo` | `text` | Opcional; obrigatória se tipo = `outro`; nula nos demais casos |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `encerrado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `atuacao_docente`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `vinculo_profissional_id` | `bigint` | Obrigatório; FK → `vinculo_profissional.id` |
| `turma_componente_curricular_id` | `bigint` | Obrigatório; FK → `turma_componente_curricular.id` |
| `funcao` | `text` | Obrigatório; CHECK `titular`, `tutor`, `auxiliar`, `substituto` |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Ambientes e conteúdo

### `ambiente_aprendizagem`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `turma_componente_curricular_id` | `bigint` | Opcional; FK → `turma_componente_curricular.id`; UNIQUE quando informado |
| `projeto_escolar_id` | `bigint` | Opcional; FK → `projeto_escolar.id`; UNIQUE quando informado |
| `situacao` | `text` | Obrigatório; DEFAULT `rascunho`; CHECK `rascunho`, `publicado`, `arquivado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `modulo`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `ambiente_aprendizagem_id` | `bigint` | Obrigatório; FK → `ambiente_aprendizagem.id` |
| `titulo` | `text` | Obrigatório; texto não vazio |
| `descricao` | `text` | Opcional |
| `ordem` | `integer` | Obrigatório; CHECK > 0; UNIQUE no ambiente |
| `situacao` | `text` | Obrigatório; DEFAULT `rascunho`; CHECK `rascunho`, `publicado`, `arquivado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `aula`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `ambiente_aprendizagem_id` | `bigint` | Obrigatório; FK → `ambiente_aprendizagem.id` |
| `modulo_id` | `bigint` | Opcional; FK composta (`modulo_id`, `ambiente_aprendizagem_id`) → `modulo(id, ambiente_aprendizagem_id)` |
| `titulo` | `text` | Obrigatório; texto não vazio |
| `descricao` | `text` | Opcional |
| `ordem` | `integer` | Obrigatório; CHECK > 0; UNIQUE no ambiente |
| `situacao` | `text` | Obrigatório; DEFAULT `rascunho`; CHECK `rascunho`, `publicada`, `arquivada` |
| `publicada_em` | `timestamptz` | Opcional; exigida se publicada; preservada se já publicada e arquivada |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `material`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `aula_id` | `bigint` | Obrigatório; FK → `aula.id` |
| `titulo` | `text` | Obrigatório; texto não vazio |
| `tipo` | `text` | Obrigatório; CHECK `arquivo`, `link` |
| `nome_arquivo` | `text` | Opcional; não vazio para arquivo; nulo para link |
| `caminho_armazenamento` | `text` | Opcional; não vazio para arquivo; nulo para link |
| `url_externa` | `text` | Opcional; não vazia para link; nula para arquivo |
| `ordem` | `integer` | Obrigatório; CHECK > 0; UNIQUE na aula |
| `situacao` | `text` | Obrigatório; DEFAULT `rascunho`; CHECK `rascunho`, `publicado`, `arquivado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Atividades e acompanhamento

### `participacao_ambiente`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `ambiente_aprendizagem_id` | `bigint` | Obrigatório; FK → `ambiente_aprendizagem.id` |
| `enturmacao_id` | `bigint` | Opcional; FK → `enturmacao.id`; UNIQUE com ambiente |
| `participacao_projeto_id` | `bigint` | Opcional; FK → `participacao_projeto.id`; UNIQUE com ambiente |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `atividade`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `ambiente_aprendizagem_id` | `bigint` | Obrigatório; FK → `ambiente_aprendizagem.id` |
| `aula_id` | `bigint` | Opcional; FK composta (`aula_id`, `ambiente_aprendizagem_id`) → `aula(id, ambiente_aprendizagem_id)` |
| `titulo` | `text` | Obrigatório; texto não vazio |
| `descricao` | `text` | Opcional |
| `prazo_entrega` | `timestamptz` | Obrigatório |
| `aceita_atraso` | `boolean` | Obrigatório; DEFAULT `false` |
| `avaliativa` | `boolean` | Obrigatório; DEFAULT `false` |
| `valor_maximo` | `numeric(7,2)` | Opcional; > 0 somente se avaliativa; nulo caso contrário |
| `situacao` | `text` | Obrigatório; DEFAULT `rascunho`; CHECK `rascunho`, `publicada`, `arquivada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `entrega`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `atividade_id` | `bigint` | Obrigatório; FK → `atividade.id` |
| `participacao_ambiente_id` | `bigint` | Obrigatório; FK → `participacao_ambiente.id` |
| `texto` | `text` | Opcional |
| `primeiro_envio_em` | `timestamptz` | Obrigatório |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `reaberta_ate` | `timestamptz` | Opcional; > prazo quando informada |
| `nota` | `numeric(7,2)` | Opcional; 0 a valor máximo da atividade |
| `devolutiva` | `text` | Opcional |
| `situacao_correcao` | `text` | Obrigatório; DEFAULT `pendente`; CHECK `pendente`, `corrigida` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `anexo_entrega`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `entrega_id` | `bigint` | Obrigatório; FK → `entrega.id` |
| `nome_arquivo` | `text` | Obrigatório; texto não vazio |
| `tipo_mime` | `text` | Obrigatório; texto não vazio |
| `tamanho_bytes` | `bigint` | Obrigatório; CHECK > 0 |
| `caminho_armazenamento` | `text` | Obrigatório; texto não vazio |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `progresso_aula`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `aula_id` | `bigint` | Obrigatório; FK → `aula.id` |
| `participacao_ambiente_id` | `bigint` | Obrigatório; FK → `participacao_ambiente.id` |
| `situacao` | `text` | Obrigatório; DEFAULT `nao_iniciada`; CHECK `nao_iniciada`, `em_andamento`, `concluida` |
| `percentual` | `numeric(5,2)` | Opcional; CHECK entre 0 e 100; nulo ou 0 se não iniciada, menor que 100 se em andamento e 100 se concluída |
| `iniciada_em` | `timestamptz` | Opcional; exigida após início |
| `concluida_em` | `timestamptz` | Opcional; exigida se concluída |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Projetos escolares

### `projeto_escolar`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `escola_id` | `bigint` | Obrigatório; FK → `escola.id` |
| `ano_letivo_id` | `bigint` | Obrigatório; FK → `ano_letivo.id` |
| `nome` | `text` | Obrigatório; texto não vazio; UNIQUE com escola e ano |
| `descricao` | `text` | Opcional |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Obrigatório; CHECK ≥ `data_inicio` |
| `situacao` | `text` | Obrigatório; DEFAULT `planejado`; CHECK `planejado`, `ativo`, `encerrado` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `participacao_projeto`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `projeto_escolar_id` | `bigint` | Obrigatório; FK → `projeto_escolar.id` |
| `matricula_escolar_id` | `bigint` | Obrigatório; FK → `matricula_escolar.id` |
| `data_entrada` | `date` | Obrigatório |
| `data_saida` | `date` | Opcional; CHECK ≥ `data_entrada` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `encerrada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `atuacao_projeto`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `projeto_escolar_id` | `bigint` | Obrigatório; FK → `projeto_escolar.id` |
| `vinculo_profissional_id` | `bigint` | Obrigatório; FK → `vinculo_profissional.id` |
| `funcao` | `text` | Obrigatório; CHECK `responsavel`, `coordenador`, `colaborador` |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Frequência escolar

### `aula_realizada`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `turma_componente_curricular_id` | `bigint` | Obrigatório; FK → `turma_componente_curricular.id` |
| `aula_id` | `bigint` | Opcional; FK → `aula.id`, com contexto validado |
| `data_aula` | `date` | Obrigatório |
| `hora_inicio` | `time` | Obrigatório |
| `duracao_minutos` | `integer` | Obrigatório; CHECK > 0 |
| `situacao` | `text` | Obrigatório; DEFAULT `prevista`; CHECK `prevista`, `realizada`, `cancelada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `frequencia_aluno`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `aula_realizada_id` | `bigint` | Obrigatório; FK → `aula_realizada.id` |
| `enturmacao_id` | `bigint` | Obrigatório; FK → `enturmacao.id` |
| `situacao` | `text` | Obrigatório; CHECK `presente`, `falta`, `falta_justificada` |
| `justificada_em` | `timestamptz` | Opcional; exigida somente em `falta_justificada` |
| `registrada_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizada_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `alteracao_frequencia`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `frequencia_aluno_id` | `bigint` | Obrigatório; FK → `frequencia_aluno.id` |
| `situacao_anterior` | `text` | Opcional; nula só no lançamento inicial |
| `situacao_nova` | `text` | Obrigatório; CHECK `presente`, `falta`, `falta_justificada` |
| `motivo` | `text` | Obrigatório; texto não vazio |
| `conta_acesso_id` | `uuid` | Obrigatório; FK → `conta_acesso.id` |
| `registrada_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

## Contas e autorização

### `conta_acesso`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `uuid` | Obrigatório; PK e FK → `auth.users.id` |
| `pessoa_id` | `bigint` | Obrigatório; FK → `pessoa.id`; UNIQUE |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `bloqueada` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `papel`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `nome` | `text` | Obrigatório; texto não vazio; único por rede ou escola criadora |
| `origem` | `text` | Obrigatório; CHECK `rede`, `escola` |
| `rede_ensino_id` | `bigint` | Opcional; FK → `rede_ensino.id`; exigida se origem = rede |
| `escola_criadora_id` | `bigint` | Opcional; FK → `escola.id`; exigida se origem = escola |
| `escopo` | `text` | Obrigatório; CHECK `rede`, `escola`, `projeto` |
| `publico` | `text` | Obrigatório; CHECK `aluno`, `profissional` |
| `descricao` | `text` | Opcional |
| `situacao` | `text` | Obrigatório; DEFAULT `ativo`; CHECK `ativo`, `inativo` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `permissao`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `codigo` | `text` | Obrigatório; UNIQUE; texto não vazio |
| `descricao` | `text` | Obrigatório; texto não vazio |
| `categoria` | `text` | Obrigatório; texto não vazio |
| `concessivel_escola` | `boolean` | Obrigatório; DEFAULT `false` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `papel_permissao`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `papel_id` | `bigint` | Obrigatório; FK → `papel.id` |
| `permissao_id` | `bigint` | Obrigatório; FK → `permissao.id` |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |

### `atribuicao_papel`

| Atributo físico | Tipo | Obrigatoriedade e restrições |
| :--- | :--- | :--- |
| `id` | `bigint identity` | Obrigatório; PK |
| `conta_acesso_id` | `uuid` | Obrigatório; FK → `conta_acesso.id` |
| `papel_id` | `bigint` | Obrigatório; FK → `papel.id` |
| `escola_id` | `bigint` | Opcional; FK → `escola.id`; nula em escopo de rede ou projeto |
| `projeto_escolar_id` | `bigint` | Opcional; FK → `projeto_escolar.id`; nula em escopo de rede ou escola |
| `data_inicio` | `date` | Obrigatório |
| `data_termino` | `date` | Opcional; CHECK ≥ `data_inicio` |
| `situacao` | `text` | Obrigatório; DEFAULT `ativa`; CHECK `ativa`, `encerrada` |
| `motivo_encerramento` | `text` | Opcional; obrigatório se encerrada |
| `criado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
| `atualizado_em` | `timestamptz` | Obrigatório; DEFAULT `now()` |
