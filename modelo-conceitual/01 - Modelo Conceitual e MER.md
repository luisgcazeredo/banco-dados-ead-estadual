# Modelo conceitual da plataforma EAD

O modelo conceitual descreve o que a plataforma precisa registrar antes de definir tabelas ou tipos de coluna. O cenário é uma rede pública estadual com várias escolas e turmas do 6º ao 9º ano. Cada escola organiza seu calendário, enquanto a rede mantém os anos letivos e o catálogo de componentes curriculares.

Os diagramas foram divididos por assunto para que as cardinalidades possam ser lidas sem cruzamentos excessivos. A Figura 20 mostra o conjunto; as Figuras 21 a 24 detalham as relações. Quando um conceito aparece em mais de uma figura, trata-se da mesma entidade.

Cada diagrama de relações é acompanhado por um quadro com os atributos principais das entidades que aparecem nele. Esses quadros usam nomes do negócio; o dicionário apresenta os nomes físicos e as restrições de cada coluna.

## Como ler as cardinalidades

| Marcação | Leitura |
| :--- | :--- |
| <code>&#124;&#124;</code> | exatamente um |
| <code>o&#124;</code> | nenhum ou um |
| <code>&#124;{</code> | um ou muitos |
| `o{` | nenhum ou muitos |

A participação mínima também importa. Uma escola pode ainda não ter turmas cadastradas, por exemplo, mas cada turma cadastrada pertence a uma escola. As restrições que dependem de datas ou de mais de uma relação são explicadas após as figuras.

## Organização do modelo

![Figura 20: mapa dos assuntos do banco](../diagramas/conceitual/FIG-020.png)

*Figura 20. Mapa de leitura dos quatro diagramas. [SVG ampliável](../diagramas/conceitual/FIG-020.svg).*

O desenvolvimento começou pelas regras da escola e da trajetória do estudante. Em seguida foram ligados os conteúdos EAD, os projetos, a frequência e as permissões de acesso. O modelo lógico traduz essas relações para PKs, FKs e relações associativas; as migrações SQL concretizam as regras que o desenho sozinho não consegue impor.

## Escola, matrícula e resultado

![Figura 21: organização escolar e trajetória acadêmica](../diagramas/conceitual/FIG-021.png)

*Figura 21. Escola, calendário, turma e trajetória acadêmica. [SVG ampliável](../diagramas/conceitual/FIG-021.svg).*

![Figura 21A: atributos principais da organização escolar e da trajetória](../diagramas/conceitual/FIG-021A.png)

*Figura 21A. Atributos principais das entidades da Figura 21. [SVG ampliável](../diagramas/conceitual/FIG-021A.svg).*

A matrícula liga um aluno a uma escola e a um ano letivo. Ela guarda número, datas de entrada e saída, situação e, se houver saída antecipada, o motivo. A turma é registrada separadamente. A enturmação informa em qual turma a matrícula esteve e por quanto tempo; assim, uma mudança de turma não exige outra matrícula.

O componente curricular é um item do catálogo da rede. Sua ocorrência em uma turma registra a carga horária e pode receber docentes diferentes dos de outra turma. A atuação docente guarda função e vigência. O resultado por componente informa nota, frequência final e aprovação ou reprovação; o resultado anual fecha a matrícula como um todo. Nenhum desses resultados é deduzido da situação administrativa da matrícula.

Cada escola mantém versões do próprio calendário, com início, término e eventos. Apenas uma versão fica ativa para a escola e o ano letivo.

## Conteúdo EAD e projetos

![Figura 22: ambiente EAD e projetos escolares](../diagramas/conceitual/FIG-022.png)

*Figura 22. Conteúdo das turmas e dos projetos. [SVG ampliável](../diagramas/conceitual/FIG-022.svg).*

![Figura 22A: atributos principais de projetos e conteúdo EAD](../diagramas/conceitual/FIG-022A.png)

*Figura 22A. Atributos principais das entidades da Figura 22. [SVG ampliável](../diagramas/conceitual/FIG-022A.svg).*

Um projeto escolar pode reunir estudantes de anos diferentes. Sua descrição, vigência e situação pertencem ao projeto; os profissionais têm funções e períodos próprios na equipe. O ambiente de aprendizagem nasce de um componente de turma ou de um projeto, nunca dos dois ao mesmo tempo.

As aulas pertencem ao ambiente. Módulos servem para agrupá-las, mas são opcionais. Uma atividade tem prazo e pode ser avaliativa. A entrega é uma resposta individual que pode conter texto, anexos ou ambos. O progresso registra o acompanhamento da aula EAD, com situação e datas; ele não equivale à presença escolar.

## Frequência escolar

![Figura 23: frequência e histórico de alterações](../diagramas/conceitual/FIG-023.png)

*Figura 23. Aula realizada, frequência e correções. [SVG ampliável](../diagramas/conceitual/FIG-023.svg).*

![Figura 23A: atributos principais da frequência escolar](../diagramas/conceitual/FIG-023A.png)

*Figura 23A. Atributos principais das entidades da Figura 23. [SVG ampliável](../diagramas/conceitual/FIG-023A.svg).*

A aula realizada é a ocorrência usada no controle de frequência. Ela tem data, horário e duração e pode existir sem aula EAD associada. Para cada estudante enturmado há, no máximo, um registro de frequência por ocorrência. O registro guarda a situação atual e a data em que uma justificativa foi aceita. Cada correção conserva situação anterior, situação nova, motivo, autor e instante da mudança.

## Contas e permissões

![Figura 24: contas, papéis e permissões](../diagramas/conceitual/FIG-024.png)

*Figura 24. Identidade de acesso e concessões. [SVG ampliável](../diagramas/conceitual/FIG-024.svg).*

![Figura 24A: atributos principais de contas e permissões](../diagramas/conceitual/FIG-024A.png)

*Figura 24A. Atributos principais das entidades da Figura 24. [SVG ampliável](../diagramas/conceitual/FIG-024A.svg).*

A pessoa pode ter uma conta de acesso e exercer mais de uma função. O papel reúne permissões; a atribuição concede um papel a uma conta durante um período e em um contexto definido. Esse contexto pode ser a rede, uma escola ou um projeto. Desse modo, a mesma conta pode atuar em mais de uma escola sem compartilhar automaticamente os acessos entre elas.

## Regras que o desenho precisa respeitar

1. Uma matrícula pertence a um aluno, uma escola e um ano letivo. A troca de turma cria outro período de enturmação.
2. Há um resultado por componente cursado e um resultado anual para o fechamento. Aprovação não é um estado da matrícula.
3. Pode haver docentes titulares, auxiliares e substitutos, mas apenas um titular ativo no mesmo componente de turma e intervalo.
4. Um ambiente de aprendizagem pertence a um componente de turma ou a um projeto. Entregas e progresso seguem a participação do aluno nesse ambiente.
5. Projetos ativos mantêm ao menos um coordenador ou responsável ativo. Seus participantes podem vir de anos escolares diferentes.
6. Somente a situação `falta` reduz o percentual de frequência. Uma justificativa aceita não apaga o lançamento anterior; ela gera um evento de alteração.
7. A pessoa tem, no máximo, uma conta na rede. Atribuições de papel respeitam o contexto e a vigência do vínculo.
8. Versões antigas do calendário são preservadas. Para cada escola e ano letivo, apenas uma versão pode permanecer ativa.

As quatro figuras detalhadas cobrem os 38 conceitos identificados. Os vínculos muitos para muitos ganham relações próprias no [modelo lógico](../modelo-logico/01%20-%20Modelo%20Logico%20e%20Normalizacao.md). Os atributos completos e as restrições físicas constam no [dicionário de dados](../dicionario/01%20-%20Glossario%20e%20Convencoes.md) e nas migrações SQL.
