# Modelo lógico e normalização

O modelo lógico organiza o banco em 39 relações. Ele parte das regras descritas no MER e mostra onde ficam as chaves, os atributos e as ligações entre os dados. O [catálogo de relações](02%20-%20Catalogo%20de%20Relacoes.md) apresenta as 328 colunas lógicas, seus tipos e as PKs e FKs. Duas colunas adicionais aparecem na implementação física para reforçar as FKs compostas de `enturmacao`.

A rede pode ter várias escolas. Cada escola mantém turmas, matrículas anuais, calendário e projetos. O componente curricular pertence ao catálogo da rede, mas sua ocorrência em uma turma tem carga horária, professores e conteúdo próprios. Essa separação permite que turmas diferentes estudem Matemática com docentes diferentes.

Os identificadores físicos usam nomes em português, no singular e em `snake_case`. A maioria das relações recebe `bigint identity`; `conta_acesso.id` usa o UUID do Supabase Auth. Datas escolares usam `date`. Instantes de registro e auditoria usam `timestamptz`.

## Rede e trajetória acadêmica

![Figura 25: rede, escola e trajetória acadêmica](../diagramas/logico/FIG-025.png)

*Figura 25. Relações da organização escolar. [SVG ampliável](../diagramas/logico/FIG-025.svg).*

`matricula_escolar` liga aluno, escola e ano letivo. `enturmacao` guarda cada intervalo em turma; ao trocar de turma, o aluno mantém a matrícula e recebe outro período. `turma_componente_curricular` liga uma disciplina do catálogo à turma que a oferece. O resultado por componente e o resultado anual são fechamentos acadêmicos distintos da situação administrativa da matrícula.

## Pessoas e docência

![Figura 26: pessoas e atuação profissional](../diagramas/logico/FIG-026.png)

*Figura 26. Perfis, vínculos e atuação docente. [SVG ampliável](../diagramas/logico/FIG-026.svg).*

Uma pessoa pode ser aluno, profissional ou responsável sem duplicar nome e identificação. O vínculo profissional informa escola e vigência. A atuação docente acrescenta o componente da turma, a função e o período. Assim é possível registrar substituições e manter o histórico de cada professor. O responsável familiar fica cadastrado para contato e tutela, sem uma conta na plataforma de aulas.

## Projetos e conteúdo

![Figura 27: projetos e conteúdo EAD](../diagramas/logico/FIG-027.png)

*Figura 27. Projetos e ambientes de aprendizagem. [SVG ampliável](../diagramas/logico/FIG-027.svg).*

Um ambiente nasce de um componente de turma ou de um projeto escolar. A restrição de origem exclusiva impede que ele aponte para os dois. Projetos podem reunir alunos de anos diferentes, desde que cada participação tenha matrícula compatível com a escola e com o ano letivo do projeto.

Toda aula EAD pertence a um ambiente. O módulo é opcional: o professor pode publicar aulas diretamente em Matemática, por exemplo, sem criar um módulo antes. Um material pertence a uma aula e guarda o link ou o caminho do arquivo, além dos metadados necessários.

## Atividades, entregas e progresso

![Figura 28: atividades e acompanhamento individual](../diagramas/logico/FIG-028.png)

*Figura 28. Participação no ambiente, entrega e progresso. [SVG ampliável](../diagramas/logico/FIG-028.svg).*

`participacao_ambiente` vem de uma enturmação ou de uma participação em projeto. A atividade tem prazo e pode ser avaliativa ou não. Há, no máximo, uma entrega por participação e atividade; ela aceita texto, anexos ou os dois formatos. O prazo e a eventual reabertura controlam as alterações posteriores.

`progresso_aula` acompanha o estudo do conteúdo EAD. Ele não repete `ambiente_aprendizagem_id`, pois o ambiente já é alcançado pela aula e pela participação. Uma regra no banco confere se os dois caminhos chegam ao mesmo ambiente. O progresso não substitui o registro oficial de frequência.

## Frequência escolar

![Figura 29: frequência escolar](../diagramas/logico/FIG-029.png)

*Figura 29. Ocorrência da aula e histórico da frequência. [SVG ampliável](../diagramas/logico/FIG-029.svg).*

`aula_realizada` representa uma ocorrência escolar com data e duração, mesmo que não haja aula EAD associada. `frequencia_aluno` guarda o estado atual para um aluno naquela ocorrência. Só `falta` reduz o percentual. Se a escola aceita uma justificativa depois do lançamento, a situação muda para `falta_justificada` e `alteracao_frequencia` registra o estado anterior, o novo estado, motivo, autor e instante.

## Contas e autorização

![Figura 30: contas, papéis e permissões](../diagramas/logico/FIG-030.png)

*Figura 30. Relações de identidade e autorização. [SVG ampliável](../diagramas/logico/FIG-030.svg).*

Cada pessoa tem, no máximo, uma conta. A conta pode receber vários papéis, inclusive em escolas ou projetos diferentes. `papel_permissao` define quais ações um papel permite; `atribuicao_papel` informa quem recebeu o papel, por quanto tempo e em qual contexto. A autorização depende também da situação da conta e do vínculo escolar ou do projeto.

Uma atribuição pertence à rede, a uma escola ou a um projeto. No terceiro caso, a escola é obtida por `projeto_escolar_id`; não se guarda uma segunda cópia de `escola_id`. Os papéis acadêmicos do modelo não são os papéis de login do PostgreSQL.

## Regras que envolvem várias relações

| Verificação | Relações principais | Implementação prevista |
| :--- | :--- | :--- |
| Escola, matrícula, turma, calendário e projeto devem pertencer à mesma rede e ao ano compatível | `escola`, `matricula_escolar`, `turma`, `calendario_escolar`, `projeto_escolar` | FKs compostas e validação transacional |
| A enturmação usa uma turma da escola e do ano da matrícula | `enturmacao`, `matricula_escolar`, `turma` | FKs compostas |
| O componente oferecido na turma pertence à rede da escola | `turma_componente_curricular`, `componente_curricular`, `turma` | FKs compostas |
| O docente atua na escola do seu vínculo | `atuacao_docente`, `vinculo_profissional`, `turma_componente_curricular` | Validação de contexto e vigência |
| O resultado por componente se refere a componente cursado | `resultado_componente`, `matricula_escolar`, `enturmacao` | Rotina de fechamento |
| Conclusão da etapa exige aprovação no 9º ano e fechamento normal | `resultado_anual`, `matricula_escolar`, `turma` | Rotina de fechamento |
| Entrega e progresso apontam para o ambiente da participação | `participacao_ambiente`, `atividade`, `entrega`, `aula`, `progresso_aula` | Validação da origem e proteção de alterações |
| Frequência usa aula realizada e enturmação vigente na data | `aula_realizada`, `frequencia_aluno`, `enturmacao` | Rotina transacional |
| Papel, contexto e período da atribuição são compatíveis | `atribuicao_papel`, `papel`, `escola`, `projeto_escolar` | Restrição de contexto e rotina de autorização |

Uma FK simples prova que o registro citado existe. Ela não basta para verificar, por exemplo, se duas relações apontam para a mesma escola ou se os períodos se sobrepõem. Por isso essas regras consideram inclusões, atualizações e chamadas concorrentes.

## Normalização

### Primeira forma normal

Os atributos guardam valores individuais. Anexos, responsáveis, docentes e permissões aparecem em relações próprias, com uma linha por vínculo. Nenhuma coluna contém uma lista de identificadores.

### Segunda forma normal

Em `turma_componente_curricular`, a chave candidata `(turma_id, componente_curricular_id)` identifica a ocorrência. Carga horária e situação dependem do par inteiro: uma turma pode oferecer vários componentes, e o mesmo componente aparece em várias turmas. `papel_permissao` segue a mesma lógica para a concessão de uma permissão a um papel em determinado período.

### Terceira forma normal e dependências condicionais

Nomes de escola, componente e pessoa permanecem nas relações de origem. Matrícula, resultado e perfis usam FKs em vez de repetir esses dados. Entrega e progresso alcançam o ambiente por suas relações de origem. A igualdade desses caminhos é uma regra de integridade, não uma coluna duplicada.

`atribuicao_papel` não repete a escola de um projeto. Quando o escopo é projeto, `projeto_escolar_id` determina a escola; `escola_id` fica nula. Essa decisão evita que uma mudança de escola no projeto deixe duas informações contraditórias.

Há quatro dependências condicionais aceitas no desenho:

1. `aula` sempre aponta para o ambiente e pode apontar para um módulo. Quando há módulo, ele deve pertencer ao mesmo ambiente. A FK composta verifica a coincidência e permite aulas sem módulo.
2. `atividade` sempre pertence ao ambiente e pode estar ligada a uma aula dele. A referência direta permite tarefas gerais do componente ou projeto; a FK composta impede aula de outro ambiente.
3. `aula_realizada` pertence ao componente da turma. A aula EAD é apoio opcional e, quando informada, deve ter origem nesse componente. O componente direto continua sendo a referência da frequência oficial.
4. `participacao_ambiente` aponta para o ambiente. No caso de projeto, a participação no projeto também permite alcançá-lo. A referência direta mantém uma única relação para entregas e progresso; uma validação confere os dois caminhos.

Essas exceções não são apresentadas como 3FN estrita. Eliminar todas as dependências exigiria relações auxiliares ou caminhos exclusivos adicionais. O projeto mantém as referências diretas para simplificar o uso, com FKs e rotinas que impedem divergências. As alternativas e as restrições correspondentes estão detalhadas no [catálogo](02%20-%20Catalogo%20de%20Relacoes.md) e no [modelo físico](../modelo-fisico/01%20-%20Implementacao%20SQL%20no%20Supabase.md).

## Referências técnicas

- [Zaniolo, 1982, sobre dependências e normalização](https://web.cs.ucla.edu/~zaniolo/papers/tods82b.pdf).
- [PostgreSQL: restrições](https://www.postgresql.org/docs/current/ddl-constraints.html).
- [PostgreSQL: CREATE TABLE e FKs compostas](https://www.postgresql.org/docs/current/sql-createtable.html).
