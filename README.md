# Banco de dados de uma plataforma EAD estadual

O projeto modela os registros acadêmicos de uma plataforma de aulas para escolas estaduais do 6º ao 9º ano. Uma rede reúne várias escolas; cada escola mantém seu calendário, suas turmas e suas matrículas. O vínculo de um aluno com a escola é registrado separadamente de sua passagem por uma turma. A mesma disciplina pode aparecer em turmas diferentes, com professores diferentes em cada uma.

O banco também contempla projetos escolares com alunos de anos distintos, conteúdo EAD, entregas de atividades, resultados por disciplina e por ano, frequência escolar e autorização de acesso. O escopo desta entrega é a modelagem, a implementação e a documentação do banco de dados.

## Modelos e documentação

O [relatório completo](pacote-final/Relatorio%20Geral%20do%20Projeto%20-%20Grupo%20Alfa.pdf) reúne os modelos, o dicionário, o SQL, os resultados das verificações e a proposta de operação. Cada parte também está disponível em um PDF próprio:

1. [Dicionário de dados e glossário](pacote-final/01%20-%20Dicionario%20de%20dados/01%20-%20Dicionario%20de%20Dados%20-%20Grupo%20Alfa.pdf)
2. [Infraestrutura e operações](pacote-final/02%20-%20Infraestrutura%20e%20operacoes/02%20-%20Infraestrutura%20e%20Operacoes%20-%20Grupo%20Alfa.pdf)
3. [Modelo conceitual](pacote-final/03%20-%20Modelo%20conceitual/03%20-%20Modelo%20Conceitual%20-%20Grupo%20Alfa.pdf)
4. [Modelo físico](pacote-final/04%20-%20Modelo%20fisico/04%20-%20Modelo%20Fisico%20-%20Grupo%20Alfa.pdf)
5. [Modelo lógico e normalização](pacote-final/05%20-%20Modelo%20logico/05%20-%20Modelo%20Logico%20-%20Grupo%20Alfa.pdf)
6. [Regras de negócio e objetos do banco](pacote-final/06%20-%20Regras%20de%20negocio%20e%20objetos/06%20-%20Regras%20e%20Objetos%20do%20Banco%20-%20Grupo%20Alfa.pdf)
7. [Versionamento da estrutura](pacote-final/07%20-%20Versionamento%20da%20estrutura/07%20-%20Versionamento%20da%20Estrutura%20-%20Grupo%20Alfa.pdf)

## Estrutura e verificações

As 23 [migrações SQL](sql/migrations/) foram executadas no SQL Editor do Supabase. O catálogo resultante contém 39 tabelas públicas e 330 colunas físicas. A auditoria também identificou 38 funções do projeto, 101 gatilhos de usuário no esquema público e uma visão interna. O [modelo físico](modelo-fisico/01%20-%20Implementacao%20SQL%20no%20Supabase.md) apresenta os comandos e as capturas das consultas de conferência.

Os [ensaios SQL](sql/tests/) usam dados fictícios e indicam quando a transação é revertida. A verificação de autorização da frequência usou papel e claim simulados no SQL Editor para uma conta de teste do Supabase Auth. Um ensaio em duas conexões verificou o bloqueio consultivo usado pela rotina. Não foram realizados login com JWT pela API nem duas chamadas completas concorrentes da função de frequência; esses limites são descritos no relatório.

Os [diagramas](diagramas/) e as [capturas de execução](evidencias/) acompanham os scripts SQL versionados.
