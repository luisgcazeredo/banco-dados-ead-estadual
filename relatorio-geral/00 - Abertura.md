# Banco de dados da plataforma EAD estadual

Este relatório documenta o banco de dados de uma plataforma de aulas para escolas estaduais do 6º ao 9º ano. O trabalho inclui as relações do negócio, os modelos conceitual, lógico e físico, as regras implementadas em PostgreSQL e a proposta de operação. O projeto Supabase foi usado para executar as migrações e conferir a estrutura com consultas e dados fictícios.

O banco separa a matrícula anual da passagem por turmas. A disciplina existe no catálogo da rede, mas cada turma tem sua própria ocorrência dela e seus próprios professores. Projetos escolares podem envolver alunos de anos diferentes. Frequência escolar, progresso em aula EAD e resultado final são registros distintos, com regras próprias.

Foram aplicadas 23 migrações. A estrutura final tem 39 tabelas e 330 colunas físicas. A auditoria do catálogo encontrou 38 funções, 101 gatilhos de usuário no esquema público e uma visão interna. Os testes por assunto foram executados em transações revertidas. Os sete casos A4 a A10 da rotina de frequência passaram no SQL Editor com papel e claim simulados para uma conta de teste existente no Supabase Auth. Duas conexões verificaram o bloqueio consultivo usado pela rotina. Login pela API com JWT real e concorrência de duas chamadas completas não foram testados; os limites das verificações estão descritos no relatório.

## Cenário do projeto

Cada escola define seu calendário e mantém turmas e matrículas. A rede compartilha os anos letivos e o catálogo curricular. Uma matrícula liga estudante, escola e ano; a enturmação registra os períodos em cada turma. O resultado por componente e o resultado anual fecham o desempenho, sem se confundirem com o estado administrativo da matrícula.

Profissionais podem trabalhar em mais de uma escola e exercer funções diferentes. Uma pessoa usa a mesma conta para seus papéis autorizados, com escopo e vigência. Responsáveis familiares são cadastrados para contato e tutela, sem acesso próprio à plataforma de aulas.

O trabalho trata do banco de dados. A arquitetura, os backups, as estimativas de capacidade e o SLA descrevem uma proposta para operação futura; o projeto acadêmico usa o plano Free e não mede uma implantação estadual. Nenhuma interface web foi desenvolvida.

## Como o relatório está organizado

O MER vem primeiro, seguido do modelo lógico, da normalização e do catálogo de relações. O dicionário descreve cada coluna e fixa os termos de negócio. Depois aparecem as migrações SQL com os resultados do Supabase, o catálogo de funções e gatilhos e o plano de DBA. A última parte explica a ordem dos arquivos e os limites dos testes.

O repositório guarda os scripts `.sql`, as fontes dos diagramas e as capturas citadas. As seções abaixo reproduzem o conteúdo das entregas específicas; cada uma também pode ser lida separadamente na sua pasta.
