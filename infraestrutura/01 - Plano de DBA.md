# Infraestrutura e operação do banco de dados

Este plano descreve como o banco acadêmico poderia ser operado em uma rede estadual. A implementação da disciplina está em um projeto Supabase Free, com dados fictícios. Capacidade, retenção, recuperação e metas de serviço abaixo são hipóteses de planejamento, não medições nem compromissos contratados.

## Arquitetura

![Figura 31: caminho lógico entre clientes, API e banco](../diagramas/infraestrutura/FIG-031.png)

*Figura 31. Arquitetura lógica proposta. [SVG ampliável](../diagramas/infraestrutura/FIG-031.svg).*

O projeto acadêmico expõe uma instância lógica PostgreSQL gerenciada pelo Supabase. A API e a autenticação fazem parte do serviço; os clientes chegam por HTTPS. O esquema `public` contém 39 tabelas e 330 colunas. Funções e uma visão de apoio ficam em `ead_internal`. A tabela `auth.users` é mantida pelo Supabase Auth e se relaciona com `conta_acesso` pelo UUID. O banco acadêmico não guarda senhas.

O painel não expõe a quantidade de servidores, nós do cluster, sub-redes internas ou réplicas físicas do provedor. Por isso a figura descreve os componentes conhecidos e o caminho de comunicação, sem inventar topologia física. Em uma implantação real, o DBA registraria região, plano, classe de computação, limites de conexão, rede e réplicas contratadas.

| Componente | Estado neste projeto | Comunicação |
| :--- | :--- | :--- |
| PostgreSQL do Supabase | Uma instância lógica observada | Recebe operações da API e do SQL Editor |
| API e Auth | Serviços gerenciados associados ao projeto | HTTPS para clientes; acesso ao banco pelo serviço |
| Pool de conexões | Componente lógico do serviço | Intermedeia parte das conexões com PostgreSQL |
| Backup e réplica | Sem PITR ou réplica contratados no Free | Exportação externa planejada para a atividade |
| Acesso administrativo | Operação restrita ao responsável pelo banco | Canal protegido, separado dos papéis de cliente |

As verificações de vigência usam `current_date`, que segue o fuso da sessão PostgreSQL. O Supabase usa UTC como padrão. Para uma rede em produção, será preciso definir o dia civil adotado por cada escola ou pela rede e testar a virada do dia. Mudar apenas o fuso padrão da instância não assegura que todas as conexões usem o mesmo valor.

## Cópias e recuperação

No projeto Free, não há backup automático do banco fornecido pelo plano. A proposta acadêmica é exportar um dump lógico antes de cada migração e uma vez por semana durante os ensaios, guardando cada cópia por 30 dias em local controlado. Essa frequência só produzirá um RPO semanal se as exportações forem de fato feitas. O [guia de backup do Supabase](https://supabase.com/docs/guides/platform/backups) distingue essa situação dos backups de planos pagos.

Para uma produção futura, a proposta é contratar PITR, manter o período de recuperação pelo plano escolhido e realizar exportações lógicas mensais para guarda externa definida pela rede. O PITR usa snapshots físicos e WAL; não se planeja uma cópia diferencial separada. Uma retenção de 14 dias para PITR e de 12 meses para as exportações é hipótese inicial, sujeita à contratação e à política de guarda de documentos escolares. [Procedimento de exportação e restauração pela CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore).

| Tipo de cópia | Projeto acadêmico Free | Produção proposta |
| :--- | :--- | :--- |
| Completa | Dump lógico antes de cada migração e uma vez por semana; retenção de 30 dias | Snapshot físico conforme o serviço PITR contratado e exportação lógica mensal; exportação retida por 12 meses |
| Incremental | Não contratado no projeto Free | Registros WAL contínuos dentro da janela PITR proposta de 14 dias |
| Diferencial | Não previsto | Não previsto como cópia separada: a recuperação combina a base física com WAL até o ponto escolhido |

A tabela descreve uma política proposta, não cópias já observadas no projeto. Antes de adotá-la, a rede precisaria contratar os recursos, medir o crescimento dos arquivos e executar restaurações periódicas em ambiente isolado.

### Sequência de recuperação

1. Registrar o incidente, interromper novas escritas e guardar os logs e a versão das migrações.
2. Escolher a última cópia íntegra ou o ponto de recuperação anterior à falha.
3. Restaurar primeiro em um projeto isolado. Não liberar esse ambiente para os clientes durante a conferência.
4. Comparar as 39 tabelas, chaves, funções, RLS e privilégios com o repositório. Conferir também a quantidade de registros esperada.
5. Executar casos de matrícula, docência, entrega, frequência e resultado anual com dados fictícios. Verificar acesso entre escolas.
6. Liberar o retorno ao serviço depois da conferência e registrar o RPO e o RTO observados.

Para o ensaio Free, o RPO de planejamento é de até sete dias se houver apenas a exportação semanal. Para a produção com PITR, propõe-se até cinco minutos, a confirmar com o serviço contratado. O RTO proposto para uma restauração de pequeno porte é de oito horas. Nenhum desses tempos foi medido neste projeto.

## Capacidade

A estimativa começa com 100 escolas e 600 estudantes por escola, totalizando 60 mil alunos. Considerando dez componentes por aluno e 80 aulas realizadas por componente no ano, o limite de planejamento é de 48 milhões de lançamentos de frequência anuais. A conta é `60.000 × 10 × 80`.

Com 100 a 200 bytes por linha, incluindo uma margem para índices e overhead, `frequencia_aluno` exigiria aproximadamente 4,8 a 9,6 GB por ano. Em cinco anos seriam 24 a 48 GB só para essa relação, antes de histórico de correções, outras tabelas, WAL e folga de operação. Uma reserva inicial de 80 a 120 GB para dados e índices permite começar o planejamento; ela deve ser recalculada com `pg_total_relation_size` após uma carga representativa. Backups e arquivos enviados pelos alunos usam armazenamento adicional.

Para concorrência, a hipótese é de 3 mil usuários simultâneos, 5% dos alunos, e até 300 solicitações ao banco em execução ou na fila durante o pico. Sessões de usuário não são conexões PostgreSQL. O orçamento inicial abaixo considera um pool limitado a aproximadamente 100 conexões com o banco; as demais solicitações aguardariam disponibilidade. Trata-se de um cenário para dimensionar teste de carga, não de capacidade comprovada no Supabase Free.

| Recurso | Hipótese inicial de produção | Critério de revisão |
| :--- | :--- | :--- |
| Disco para dados e índices | 80 a 120 GB, com cópias e anexos em armazenamento separado | Recalcular após carga representativa e projeção de cinco anos |
| CPU | 8 vCPU como ponto de partida; cenário de ampliação para 16 vCPU | Medir utilização sustentada, fila e latência p95 sob 3 mil sessões simuladas |
| Memória RAM | 32 GB como ponto de partida; cenário de ampliação para 64 GB | Medir cache efetivo, uso por conexão, ordenações e pressão de memória |
| Concorrência | 3 mil sessões de usuário, até 300 solicitações no pico e cerca de 100 conexões no pool | Ajustar pool e computação sem ultrapassar os limites do plano contratado |

Os valores de CPU e RAM são reservas de planejamento. Não decorrem diretamente do número de estudantes: consultas, índices, tamanho das respostas e tempo de cada transação determinam a carga real. O teste deve medir latência p95, CPU, memória, I/O e espera por conexão, inclusive na chamada de frequência. Se essas medidas excederem as metas de serviço, o plano ou as consultas terão de ser revistos. Particionamento por ano letivo só será considerado se a carga representativa mostrar degradação nas consultas de frequência.

## Segurança e acesso

| Perfil | Acesso previsto | Limite |
| :--- | :--- | :--- |
| Aluno | Aulas, entregas e resultados próprios | Nenhum dado de outro aluno ou escola |
| Professor | Conteúdo, atividades e frequência do componente atribuído | Função, escola e vigência da atribuição |
| Gestão escolar | Operações acadêmicas da escola | Papel e escola vigentes |
| Gestão da rede | Operações concedidas para escolas da rede | Escopo explícito do papel |
| DBA | Esquema e operações administrativas auditadas | Acesso individual, conforme necessidade |
| `anon` | Nenhum dado acadêmico | Sem leitura ou escrita nas tabelas do projeto |

A tabela descreve a meta de autorização da plataforma. No banco atual, RLS está ativa nas 39 tabelas e os privilégios diretos de `anon` e `authenticated` foram revogados. As políticas de leitura e escrita das demais operações de cliente não foram publicadas. A função `registrar_frequencia` aceita `authenticated` e confere conta, papel, permissão e contexto. Os testes A4 a A10 simularam o papel e o claim no SQL Editor com uma conta fictícia existente em `auth.users`; não houve login pela API. Essa conta permanece sem vínculo acadêmico persistido e deve ser removida ao encerrar os ensaios.

Administradores usam credenciais individuais e MFA. Acesso e papéis devem ser revistos a cada trimestre e quando um profissional muda de função ou deixa a escola. Segredos de serviço ficam fora do repositório. Uma suspeita de exposição exige revogação e rotação imediatas. Para alunos, recuperação segura e senhas fortes são mais adequadas do que trocas periódicas sem motivo.

A rede pública deve definir a finalidade do tratamento, a base legal, a retenção e quem responde pelos pedidos dos titulares. Dados de crianças e adolescentes exigem atenção ao melhor interesse do estudante. O modelo limita a visibilidade por escola e papel, preserva histórico de alterações e prevê proteção das cópias. Estas são medidas técnicas propostas; não constituem certificação jurídica de conformidade com a LGPD. O GDPR só seria aplicável se houver tratamento alcançado por sua jurisdição.

## Metas de serviço

| Medida | Meta para produção futura | Verificação |
| :--- | :--- | :--- |
| Disponibilidade mensal | 99,5% | Monitoramento externo a cada minuto, com manutenção comunicada em separado |
| Consulta simples | p95 de até 2 segundos | Medição na API sob carga representativa |
| Registro de frequência | p95 de até 3 segundos | Tempo da transação e da resposta |
| Incidente crítico | Atendimento iniciado em 30 minutos | Registro do chamado |
| Manutenção programada | Domingo, das 02h às 04h, aviso com 72 horas | Registro de janela e impacto |

São metas propostas, sem medição ou garantia no plano Free. Um incidente crítico envolve indisponibilidade geral, perda de dados ou acesso indevido. O nível alto cobre bloqueio de frequência ou resultado em várias escolas. Falha localizada com alternativa manual é média; consulta lenta sem risco aos registros é baixa.

## Referências

- [Supabase: backups do banco](https://supabase.com/docs/guides/platform/backups)
- [Supabase: exportação e restauração com CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)
- [Supabase: segurança da API](https://supabase.com/docs/guides/api/securing-your-api)
- [Supabase: Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security)
- [Supabase: configuração do banco](https://supabase.com/docs/guides/database/postgres/configuration)
- [PostgreSQL: datas e fusos](https://www.postgresql.org/docs/current/functions-datetime.html)
- [Lei Geral de Proteção de Dados Pessoais](https://planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709compilado.htm)
