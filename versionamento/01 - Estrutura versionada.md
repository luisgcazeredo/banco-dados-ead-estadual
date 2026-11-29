# Versionamento da estrutura do banco

Repositório GitHub: https://github.com/luisgcazeredo/banco-dados-ead-estadual

A estrutura do banco está em 23 arquivos SQL, guardados em [`sql/migrations`](../sql/migrations/). A numeração no nome define a ordem de aplicação. Os ensaios e consultas de auditoria ficam em [`sql/tests`](../sql/tests/); eles não alteram a ordem das migrações. O [modelo físico](../modelo-fisico/01%20-%20Implementacao%20SQL%20no%20Supabase.md) reproduz integralmente o código das migrações e mostra as capturas das execuções.

O [export consolidado da estrutura](../sql/export/estrutura_consolidada.sql) reúne as 23 migrações em um arquivo SQL, sem registros acadêmicos. Ele reproduz o conteúdo dos scripts versionados; não é uma extração do catálogo remoto por `pg_dump`. As definições de funções, gatilhos e da visão interna estão nas migrações correspondentes. A operação de frequência usa função PostgreSQL, sem um objeto `CREATE PROCEDURE` separado.

## Organização dos arquivos

As migrações começam pela rede, escola e calendário. Em seguida criam pessoas, trajetória acadêmica, vínculos profissionais, conteúdo, projetos, atividades, enturmação temporal, contas e frequência. Os arquivos 025 e 026 revogam privilégios diretos dos papéis de cliente, inclusive concessões padrão futuras. A aplicação segue a ordem dos nomes dos arquivos.

### Inventário das migrações

| Arquivo SQL | Conteúdo principal |
| :--- | :--- |
| [`001_rede_calendario`](../sql/migrations/202611250001_rede_calendario.sql) | Rede, escola, ano letivo e calendário |
| [`002_integridade_rede_calendario`](../sql/migrations/202611250002_integridade_rede_calendario.sql) | Regras de contexto e auditoria do calendário |
| [`003_pessoas_perfis`](../sql/migrations/202611250003_pessoas_perfis.sql) | Pessoa, aluno, profissional e responsável |
| [`004_trajetoria_academica`](../sql/migrations/202611250004_trajetoria_academica.sql) | Turma, matrícula, enturmação e resultados |
| [`005_protecao_contexto_academico`](../sql/migrations/202611250005_protecao_contexto_academico.sql) | Integridade da trajetória escolar |
| [`006_profissionais_docencia`](../sql/migrations/202611250006_profissionais_docencia.sql) | Vínculos profissionais e atuação docente |
| [`007_remover_chave_composta_redundante`](../sql/migrations/202611250007_remover_chave_composta_redundante.sql) | Ajuste de restrição redundante |
| [`008_ambiente_conteudo`](../sql/migrations/202611250008_ambiente_conteudo.sql) | Ambientes, módulos, aulas e materiais |
| [`009_projetos_escolares`](../sql/migrations/202611250009_projetos_escolares.sql) | Projetos, equipe e participantes |
| [`010_integridade_projetos`](../sql/migrations/202611250010_integridade_projetos.sql) | Validações de projeto e contexto |
| [`011_protecao_estado_projetos`](../sql/migrations/202611250011_protecao_estado_projetos.sql) | Proteção das mudanças de estado |
| [`012_remover_unicidade_contexto_projeto`](../sql/migrations/202611250012_remover_unicidade_contexto_projeto.sql) | Correção de unicidade do projeto |
| [`013_atividades_entregas_progresso`](../sql/migrations/202611260013_atividades_entregas_progresso.sql) | Atividades, entregas, anexos e progresso |
| [`014_integridade_atividades`](../sql/migrations/202611260014_integridade_atividades.sql) | Regras de entrega e participação |
| [`015_enturmacao_sem_sobreposicao`](../sql/migrations/202611260015_enturmacao_sem_sobreposicao.sql) | Impedimento de períodos sobrepostos |
| [`018_contas_papeis_permissoes`](../sql/migrations/202611260018_contas_papeis_permissoes.sql) | Contas, papéis, permissões e atribuições |
| [`019_integridade_contas_papeis`](../sql/migrations/202611260019_integridade_contas_papeis.sql) | Vigência e contexto de autorização |
| [`021_frequencia_escolar`](../sql/migrations/202611260021_frequencia_escolar.sql) | Aula realizada, frequência e histórico |
| [`022_integridade_frequencia`](../sql/migrations/202611260022_integridade_frequencia.sql) | Validação da frequência escolar |
| [`023_registrar_frequencia`](../sql/migrations/202611260023_registrar_frequencia.sql) | Função controlada de lançamento |
| [`024_resumo_frequencia`](../sql/migrations/202611260024_resumo_frequencia.sql) | Visão interna de apoio |
| [`025_restringir_privilegios_cliente`](../sql/migrations/202611260025_restringir_privilegios_cliente.sql) | Revogação de privilégios diretos |
| [`026_restringir_privilegios_futuros`](../sql/migrations/202611260026_restringir_privilegios_futuros.sql) | Proteção das concessões futuras |

A pasta de testes contém transações com dados fictícios e consultas somente de leitura. Cada arquivo explica suas condições de execução; vários ensaios terminam com `ROLLBACK`. Os scripts 036 e 037 usaram uma conta fictícia criada separadamente em Supabase Auth: o primeiro reverteu os dados acadêmicos, e o segundo confirmou que esses dados não persistiram. A conta Auth não foi removida por esse `ROLLBACK`.

Os diagramas em PNG e SVG estão em [`diagramas`](../diagramas/). As capturas do SQL Editor ficam em [`evidencias`](../evidencias/). O arquivo SQL consolidado serve para leitura e para instalação inicial em um projeto Supabase vazio. Como contém os comandos originais de criação, não deve ser aplicado sobre o banco já instalado.

## Reprodução

1. Criar um projeto PostgreSQL isolado no Supabase.
2. Aplicar os arquivos de `sql/migrations` na ordem lexicográfica dos nomes. Cada migração deve ser executada uma única vez.
3. Consultar o catálogo do PostgreSQL para conferir 39 tabelas públicas, 330 colunas físicas, 38 funções do projeto, 101 gatilhos de usuário no esquema público e uma visão interna.
4. Executar os testes de `sql/tests` conforme as observações de cada arquivo. Usar apenas dados fictícios e conferir o estado após cada `ROLLBACK`.
5. Comparar os resultados com as capturas e as consultas reproduzidas no modelo físico.
