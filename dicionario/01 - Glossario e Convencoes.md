# Dicionário de dados e termos do projeto

## Como usar este dicionário

As 39 relações do modelo lógico têm 328 atributos. Na implementação, `enturmacao` ganhou `escola_id` e `ano_letivo_id` para permitir duas FKs compostas; por isso o banco físico possui 330 colunas. As duas colunas de apoio também estão descritas aqui.

Cada atributo aparece sob sua relação com o nome usado na escola, o nome da coluna, tipo PostgreSQL, nulidade, padrão, finalidade e restrições. O nome físico usa `snake_case`. O identificador `id` serve às ligações internas e não substitui códigos administrativos, como `codigo_inep` e `numero_matricula`.

`bigint identity` é gerado pelo PostgreSQL. "Sem padrão" significa que a definição da coluna não fornece valor automático. CPF, CEP e código INEP usam `text` para conservar zeros à esquerda, com verificação de formato. `date` guarda o dia escolar; `timestamptz` guarda o instante com informação de fuso.

`criado_em` não deve mudar após a inserção. `atualizado_em` recebe `now()` na criação e é mantido por trigger nas alterações. O valor padrão, sozinho, não atualiza uma linha existente.

## Relações por assunto

| Domínio | Conteúdo |
| :--- | :--- |
| [Rede, escolas e calendário](02%20-%20Rede%20Escola%20e%20Calendario.md) | Rede mantenedora, unidades, anos letivos e eventos de cada calendário escolar. |
| [Pessoas, perfis e responsáveis](03%20-%20Pessoas%20Perfis%20e%20Responsaveis.md) | Identidade compartilhada, perfis e relações familiares ou de tutela. |
| [Matrículas, turmas e resultados](04%20-%20Matriculas%20Turmas%20e%20Resultados.md) | Vínculo anual, enturmação, componentes e fechamentos oficiais. |
| [Profissionais e docência](05%20-%20Profissionais%20e%20Docencia.md) | Vínculos com escolas e atuação em componentes de turmas. |
| [Ambientes, aulas e materiais](06%20-%20Ambientes%20Aulas%20e%20Materiais.md) | Conteúdo EAD de componentes ou projetos. |
| [Atividades, entregas e progresso](07%20-%20Atividades%20Entregas%20e%20Progresso.md) | Tarefas, respostas, anexos e acompanhamento individual. |
| [Projetos escolares](08%20-%20Projetos%20Escolares.md) | Projetos, estudantes participantes e equipe. |
| [Frequência escolar](09%20-%20Frequencia%20Escolar.md) | Ocorrências escolares, presença atual e histórico de correções. |
| [Contas, papéis e permissões](10%20-%20Contas%20Papeis%20e%20Permissoes.md) | Identidade de acesso e autorização por contexto. |

## Termos usados no projeto

| Termo | Definição adotada neste projeto |
| :--- | :--- |
| Rede de ensino | Mantenedora que reúne escolas e define anos letivos e catálogo curricular comuns. |
| Escola | Unidade da rede que mantém matrículas, turmas, calendário e projetos próprios. |
| Ano letivo | Referência anual da rede. As datas concretas de funcionamento são definidas no calendário de cada escola. |
| Calendário escolar | Versão do conjunto de datas e eventos de uma escola em um ano letivo. Apenas uma versão pode estar ativa por escola e ano. |
| Dia letivo | Dia que integra a contagem escolar. O indicador do evento deve ser coerente com seu tipo; vários eventos no mesmo dia não representam vários dias letivos. |
| Pessoa | Identidade compartilhada; pode ter perfis de aluno, profissional e responsável sem duplicar cadastro. |
| Aluno | Perfil estudantil da pessoa, preservado entre anos e escolas. |
| Responsável | Perfil de familiar, tutor ou contato vinculado ao aluno; esse perfil isolado não recebe acesso à plataforma de aulas. |
| Matrícula escolar | Vínculo anual de um aluno com uma escola. Uma transferência encerra o vínculo de origem; outra escola do sistema cria novo vínculo. |
| Enturmação | Período em que uma matrícula participa de uma turma. Uma troca de turma encerra um período e inicia outro sem recriar a matrícula. |
| Turma | Grupo regular de uma escola em um ano letivo, como 7º A. Não é sinônimo de matrícula ou projeto. |
| Componente curricular | Disciplina ou eletiva do catálogo da rede, como Matemática. |
| Componente da turma | Ocorrência de um componente em uma turma determinada, com carga horária, docentes, conteúdo e aulas próprias. |
| Vínculo profissional | Relação temporal do profissional com uma escola; uma pessoa pode ter vínculos com mais de uma unidade. |
| Atuação docente | Função temporal de titular, tutor, auxiliar ou substituto em um componente da turma. |
| Resultado por componente | Fechamento oficial de aprovação ou reprovação no componente, com nota e frequência final. |
| Resultado anual | Fechamento oficial geral da matrícula, separado do estado administrativo do vínculo. |
| Situação da matrícula | Estado do vínculo: `ativa`, `finalizada` (término normal) ou `encerrada` (saída antecipada). Não informa aprovação. |
| Motivo de encerramento | Razão da saída antecipada, como transferência ou abandono. `outro` exige descrição feita pela escola. |
| Projeto escolar | Iniciativa pedagógica própria que pode reunir estudantes de diferentes anos escolares e oferecer conteúdo EAD sem constituir turma regular. |
| Participação no projeto | Período em que uma matrícula escolar integra um projeto. |
| Equipe do projeto | Profissionais ligados ao projeto como responsáveis, coordenadores ou colaboradores por períodos definidos. |
| Ambiente de aprendizagem | Espaço de conteúdo EAD de um componente da turma **ou** de um projeto escolar. |
| Módulo | Agrupamento opcional de aulas dentro de um ambiente. Aulas podem existir diretamente no ambiente. |
| Aula EAD | Conteúdo que o aluno acompanha na plataforma; não equivale automaticamente a uma aula realizada pela escola. |
| Aula realizada | Ocorrência escolar com data e duração usada no controle oficial de frequência; pode ter apoio de aula EAD. |
| Material | Arquivo ou link associado a uma aula EAD; o banco guarda metadados e caminho, não o binário do arquivo. |
| Atividade | Tarefa com prazo de envio. Pode receber texto, arquivo ou ambos e pode ser avaliativa ou não. |
| Entrega | Resposta única de uma participação a uma atividade, editável segundo prazo e reabertura. |
| Progresso da aula | Acompanhamento individual do conteúdo EAD; não é lançamento de presença. |
| Frequência do aluno | Situação atual de presença em uma aula realizada. Somente `falta` reduz o percentual. |
| Falta justificada | Falta cuja justificativa foi aceita pela escola; não reduz a frequência e mantém histórico da correção. |
| Conta de acesso | Identidade autenticada vinculada a uma pessoa; permanece única mesmo com papéis em escolas diferentes. |
| Papel | Conjunto de permissões destinado a aluno ou profissional, com origem na rede ou escola e escopo definido. |
| Origem do papel | Quem mantém o papel: rede ou escola. Não se confunde com o escopo em que ele é atribuído. |
| Escopo do papel | Contexto em que o papel pode ser exercido: rede, escola ou projeto. |
| Permissão | Ação de código estável concedida a um papel, como corrigir uma atividade. |
| Atribuição de papel | Concessão temporal de um papel a uma conta em um contexto de rede, escola ou projeto. No escopo de projeto, a escola é obtida do projeto. |

## Termos que não são equivalentes

| Termos próximos | Distinção operacional |
| :--- | :--- |
| Matrícula × enturmação | A matrícula pertence à escola e ao ano; a enturmação pertence a um período em turma. |
| Componente curricular × componente da turma | O primeiro é catálogo da rede; o segundo é sua ocorrência concreta em uma turma. |
| Resultado × situação da matrícula | Resultado informa rendimento (`aprovado` ou `reprovado`); situação informa se o vínculo está ativo, finalizado ou encerrado. |
| Aula EAD × aula realizada | A primeira é conteúdo; a segunda é ocorrência escolar para presença. |
| Progresso × frequência | Progresso mede avanço no conteúdo; frequência registra comparecimento escolar. |
| Papel × atribuição de papel | Papel define capacidades; atribuição concede essas capacidades a uma conta em contexto e período. |
| Origem × escopo do papel | Origem identifica quem criou o papel; escopo limita onde ele pode ser usado. |
| Evento × dia letivo | Um evento pode marcar reunião, avaliação ou feriado; a contagem de dias letivos considera datas distintas, não a quantidade de eventos. |

O [modelo lógico e a normalização](../modelo-logico/01%20-%20Modelo%20Logico%20e%20Normalizacao.md)
apresentam as relações e as regras que dependem de mais de uma tabela.
