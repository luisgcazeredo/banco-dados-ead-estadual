# Regras de negócio e objetos do banco

As FKs, os índices únicos e as restrições `CHECK` resolvem as regras que cabem em uma linha ou em uma ligação direta. Quando uma decisão depende de períodos, de outras tabelas ou de histórico, o PostgreSQL executa uma função por trigger. O [modelo físico](../modelo-fisico/01%20-%20Implementacao%20SQL%20no%20Supabase.md) mostra o código aplicado; os arquivos executáveis estão em [`sql/migrations`](../sql/migrations/).

## Regras implementadas

A matrícula pertence a um aluno, uma escola e um ano letivo. Seus períodos de enturmação não podem se sobrepor. A turma oferece componentes do catálogo da rede, e cada atuação docente deve respeitar a escola, o componente e a vigência do vínculo profissional. O banco rejeita dois titulares simultâneos para o mesmo componente da turma.

O ambiente EAD tem uma única origem: componente de turma ou projeto escolar. Aulas podem ser publicadas sem módulo. Atividades têm prazo; uma entrega pode ser texto, anexo ou ambos e segue as regras de reabertura. Projetos ativos mantêm equipe responsável e aceitam estudantes de anos diferentes, desde que a matrícula seja compatível.

A frequência depende de aula realizada e enturmação vigente. A escola pode justificar uma falta depois do lançamento. Nesse caso, o registro atual é corrigido e o histórico conserva autor, motivo e estados anterior e novo. Somente `falta` reduz o percentual. Resultados por componente e resultado anual são fechamentos separados; a frequência parcial não decide aprovação.

A conta de acesso pertence à pessoa, não a uma escola ou a um perfil acadêmico. Papéis, permissões e atribuições registram origem, contexto e período. RLS está ativa nas 39 tabelas, e os perfis de cliente não têm acesso direto às relações acadêmicas enquanto não houver políticas específicas para cada operação.

## Funções

O catálogo encontrou 37 funções internas e a função pública `registrar_frequencia`. Funções de trigger recebem o contexto fornecido pelo PostgreSQL, como `NEW`, `OLD`, `TG_OP` e `TG_TABLE_NAME`; retornam `trigger` ou rejeitam a operação. A função pública recebe os quatro argumentos indicados abaixo e devolve o identificador da frequência gravada.
| Função | Entrada | Saída | Objetivo | Migração |
| :--- | :--- | :--- | :--- | :--- |
| `ead_internal.manter_auditoria` | Contexto do trigger | `trigger` | Atualiza automaticamente a data de alteração da linha. | `202611250002_integridade_rede_calendario.sql` |
| `ead_internal.validar_rede_calendario` | Contexto do trigger | `trigger` | Confere rede, escola, ano e intervalo do calendário escolar. | `202611250002_integridade_rede_calendario.sql` |
| `ead_internal.proteger_rede_escola_calendario` | Contexto do trigger | `trigger` | Impede mudança de rede da escola que invalide calendários. | `202611250002_integridade_rede_calendario.sql` |
| `ead_internal.proteger_rede_ano_calendario` | Contexto do trigger | `trigger` | Impede mudança de rede do ano que invalide calendários. | `202611250002_integridade_rede_calendario.sql` |
| `ead_internal.validar_contexto_trajetoria` | Contexto do trigger | `trigger` | Confere matrícula, enturmação, turma, componente e resultados no mesmo contexto escolar. | `202611250004_trajetoria_academica.sql` |
| `ead_internal.proteger_rede_trajetoria` | Contexto do trigger | `trigger` | Protege referências acadêmicas contra mudança posterior da rede. | `202611250005_protecao_contexto_academico.sql` |
| `ead_internal.proteger_matricula_com_resultado` | Contexto do trigger | `trigger` | Impede alterações de matrícula incompatíveis com resultados registrados. | `202611250005_protecao_contexto_academico.sql` |
| `ead_internal.validar_vinculo_atuacao` | Contexto do trigger | `trigger` | Confere vínculo profissional, escola, componente e período da atuação docente. | `202611250006_profissionais_docencia.sql` |
| `ead_internal.validar_publicacao_conteudo` | Contexto do trigger | `trigger` | Valida ambiente, módulo, aula e material antes de publicar ou mover conteúdo. | `202611250008_ambiente_conteudo.sql` |
| `ead_internal.validar_projeto_escolar` | Contexto do trigger | `trigger` | Confere escola, ano letivo, rede e período do projeto. | `202611250010_integridade_projetos.sql` |
| `ead_internal.validar_atuacao_projeto` | Contexto do trigger | `trigger` | Confere profissional, função e vigência da equipe do projeto. | `202611250010_integridade_projetos.sql` |
| `ead_internal.validar_participacao_projeto` | Contexto do trigger | `trigger` | Confere matrícula, escola, ano e período da participação estudantil. | `202611250010_integridade_projetos.sql` |
| `ead_internal.exigir_lider_projeto` | Contexto do trigger | `trigger` | Exige responsável ou coordenador vigente no projeto ativo. | `202611250010_integridade_projetos.sql` |
| `ead_internal.proteger_pais_projeto` | Contexto do trigger | `trigger` | Impede mudanças nas entidades de origem que invalidem projeto, equipe ou participantes. | `202611250010_integridade_projetos.sql` |
| `ead_internal.validar_ambiente_projeto` | Contexto do trigger | `trigger` | Confere vínculo exclusivo entre ambiente de aprendizagem e projeto. | `202611250010_integridade_projetos.sql` |
| `ead_internal.proteger_estado_projeto` | Contexto do trigger | `trigger` | Impede estado e período do projeto incompatíveis com conteúdo e equipe ativos. | `202611250011_protecao_estado_projetos.sql` |
| `ead_internal.validar_participacao_ambiente` | Contexto do trigger | `trigger` | Confere a origem regular ou de projeto da participação no ambiente. | `202611260014_integridade_atividades.sql` |
| `ead_internal.validar_atividade` | Contexto do trigger | `trigger` | Valida contexto, prazo e estado de atividade e aula opcional. | `202611260014_integridade_atividades.sql` |
| `ead_internal.validar_entrega` | Contexto do trigger | `trigger` | Valida autoria, prazo, reabertura e estado da entrega. | `202611260014_integridade_atividades.sql` |
| `ead_internal.validar_anexo_entrega` | Contexto do trigger | `trigger` | Confere vínculo e estado do arquivo anexado à entrega. | `202611260014_integridade_atividades.sql` |
| `ead_internal.exigir_conteudo_entrega` | Contexto do trigger | `trigger` | Exige texto ou anexo para entrega efetiva ao fim da transação. | `202611260014_integridade_atividades.sql` |
| `ead_internal.validar_progresso_aula` | Contexto do trigger | `trigger` | Confere aluno, aula, ambiente e coerência do percentual de progresso. | `202611260014_integridade_atividades.sql` |
| `ead_internal.proteger_pais_atividades` | Contexto do trigger | `trigger` | Impede mudanças de origem que invalidem atividades, entregas e progresso. | `202611260014_integridade_atividades.sql` |
| `ead_internal.impedir_sobreposicao_enturmacao` | Contexto do trigger | `trigger` | Rejeita períodos de enturmação sobrepostos da mesma matrícula, com trava transacional. | `202611260015_enturmacao_sem_sobreposicao.sql` |
| `ead_internal.validar_conta_acesso` | Contexto do trigger | `trigger` | Exige pessoa com perfil elegível para manter conta de acesso. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.proteger_perfil_com_conta` | Contexto do trigger | `trigger` | Impede remover o último perfil elegível de pessoa com conta. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.validar_papel` | Contexto do trigger | `trigger` | Confere origem, rede ou escola criadora e escopo do papel. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.validar_permissao` | Contexto do trigger | `trigger` | Protege atributos do catálogo de permissões. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.validar_papel_permissao` | Contexto do trigger | `trigger` | Confere concessão, vigência e ausência de períodos sobrepostos. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.validar_atribuicao_papel` | Contexto do trigger | `trigger` | Confere pessoa, papel, origem, escopo, escola, projeto e período da atribuição. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.proteger_origem_atribuicao` | Contexto do trigger | `trigger` | Impede mudança de vínculo de origem que deixe atribuição ativa inválida. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.proteger_rede_atribuicao` | Contexto do trigger | `trigger` | Impede mudança de rede da escola que invalide papel atribuído. | `202611260019_integridade_contas_papeis.sql` |
| `ead_internal.validar_aula_realizada` | Contexto do trigger | `trigger` | Confere componente da aula EAD e estabiliza ocorrência com frequência lançada. | `202611260022_integridade_frequencia.sql` |
| `ead_internal.validar_frequencia_aluno` | Contexto do trigger | `trigger` | Exige aula realizada e enturmação vigente na mesma turma; preserva origem e data inicial. | `202611260022_integridade_frequencia.sql` |
| `ead_internal.proibir_edicao_alteracao_frequencia` | Contexto do trigger | `trigger` | Mantém imutável a trilha de alterações de frequência. | `202611260022_integridade_frequencia.sql` |
| `ead_internal.proteger_pais_frequencia` | Contexto do trigger | `trigger` | Impede mudanças de turma, período, aula ou ambiente que invalidem frequência. | `202611260022_integridade_frequencia.sql` |
| `ead_internal.exigir_rotina_frequencia` | Contexto do trigger | `trigger` | Bloqueia escrita direta sem a operação controlada e proíbe excluir frequência. | `202611260023_registrar_frequencia.sql` |
| `public.registrar_frequencia` | p_aula_realizada_id bigint, p_enturmacao_id bigint, p_situacao text, p_motivo text | `bigint` | Registra ou corrige frequência com Auth, permissão escolar, motivo e histórico transacional. | `202611260023_registrar_frequencia.sql` |
## Gatilhos

Os 101 gatilhos de usuário encontrados no esquema `public` têm correspondência nominal nos scripts. A migração 004 cria sete gatilhos de auditoria por um laço SQL; eles aparecem individualmente no catálogo abaixo. A coluna de evento mostra quando a função é chamada. As condições completas estão nos scripts apontados na última coluna.
| Trigger | Tabela | Momento e evento | Função | Migração |
| :--- | :--- | :--- | :--- | :--- |
| `rede_ensino_auditoria_trg` | `rede_ensino` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250002_integridade_rede_calendario.sql` |
| `escola_auditoria_trg` | `escola` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250002_integridade_rede_calendario.sql` |
| `ano_letivo_auditoria_trg` | `ano_letivo` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250002_integridade_rede_calendario.sql` |
| `calendario_escolar_auditoria_trg` | `calendario_escolar` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250002_integridade_rede_calendario.sql` |
| `evento_calendario_auditoria_trg` | `evento_calendario` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250002_integridade_rede_calendario.sql` |
| `calendario_escolar_rede_trg` | `calendario_escolar` | BEFORE INSERT/UPDATE | `ead_internal.validar_rede_calendario` | `202611250002_integridade_rede_calendario.sql` |
| `escola_rede_calendario_trg` | `escola` | BEFORE UPDATE | `ead_internal.proteger_rede_escola_calendario` | `202611250002_integridade_rede_calendario.sql` |
| `ano_letivo_rede_calendario_trg` | `ano_letivo` | BEFORE UPDATE | `ead_internal.proteger_rede_ano_calendario` | `202611250002_integridade_rede_calendario.sql` |
| `pessoa_auditoria_trg` | `pessoa` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250003_pessoas_perfis.sql` |
| `aluno_auditoria_trg` | `aluno` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250003_pessoas_perfis.sql` |
| `profissional_auditoria_trg` | `profissional` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250003_pessoas_perfis.sql` |
| `responsavel_auditoria_trg` | `responsavel` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250003_pessoas_perfis.sql` |
| `responsabilidade_aluno_auditoria_trg` | `responsabilidade_aluno` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250003_pessoas_perfis.sql` |
| `turma_contexto_trg` | `turma` | BEFORE INSERT/UPDATE | `ead_internal.validar_contexto_trajetoria` | `202611250004_trajetoria_academica.sql` |
| `matricula_contexto_trg` | `matricula_escolar` | BEFORE INSERT/UPDATE | `ead_internal.validar_contexto_trajetoria` | `202611250004_trajetoria_academica.sql` |
| `turma_componente_contexto_trg` | `turma_componente_curricular` | BEFORE INSERT/UPDATE | `ead_internal.validar_contexto_trajetoria` | `202611250004_trajetoria_academica.sql` |
| `resultado_componente_cursado_trg` | `resultado_componente` | BEFORE INSERT/UPDATE | `ead_internal.validar_contexto_trajetoria` | `202611250004_trajetoria_academica.sql` |
| `resultado_anual_conclusao_trg` | `resultado_anual` | BEFORE INSERT/UPDATE | `ead_internal.validar_contexto_trajetoria` | `202611250004_trajetoria_academica.sql` |
| `turma_auditoria_trg` | `turma` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `matricula_escolar_auditoria_trg` | `matricula_escolar` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `enturmacao_auditoria_trg` | `enturmacao` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `componente_curricular_auditoria_trg` | `componente_curricular` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `turma_componente_curricular_auditoria_trg` | `turma_componente_curricular` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `resultado_componente_auditoria_trg` | `resultado_componente` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `resultado_anual_auditoria_trg` | `resultado_anual` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250004_trajetoria_academica.sql` |
| `escola_proteger_rede_trajetoria_trg` | `escola` | BEFORE UPDATE | `ead_internal.proteger_rede_trajetoria` | `202611250005_protecao_contexto_academico.sql` |
| `ano_proteger_rede_trajetoria_trg` | `ano_letivo` | BEFORE UPDATE | `ead_internal.proteger_rede_trajetoria` | `202611250005_protecao_contexto_academico.sql` |
| `componente_proteger_rede_trajetoria_trg` | `componente_curricular` | BEFORE UPDATE | `ead_internal.proteger_rede_trajetoria` | `202611250005_protecao_contexto_academico.sql` |
| `matricula_proteger_resultado_trg` | `matricula_escolar` | BEFORE UPDATE | `ead_internal.proteger_matricula_com_resultado` | `202611250005_protecao_contexto_academico.sql` |
| `atuacao_docente_validar_vinculo_trg` | `atuacao_docente` | BEFORE INSERT/UPDATE | `ead_internal.validar_vinculo_atuacao` | `202611250006_profissionais_docencia.sql` |
| `vinculo_profissional_proteger_atuacao_trg` | `vinculo_profissional` | BEFORE UPDATE | `ead_internal.validar_vinculo_atuacao` | `202611250006_profissionais_docencia.sql` |
| `vinculo_profissional_auditoria_trg` | `vinculo_profissional` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250006_profissionais_docencia.sql` |
| `atuacao_docente_auditoria_trg` | `atuacao_docente` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250006_profissionais_docencia.sql` |
| `modulo_validar_publicacao_trg` | `modulo` | BEFORE INSERT/UPDATE | `ead_internal.validar_publicacao_conteudo` | `202611250008_ambiente_conteudo.sql` |
| `aula_validar_publicacao_trg` | `aula` | BEFORE INSERT/UPDATE | `ead_internal.validar_publicacao_conteudo` | `202611250008_ambiente_conteudo.sql` |
| `material_validar_publicacao_trg` | `material` | BEFORE INSERT/UPDATE | `ead_internal.validar_publicacao_conteudo` | `202611250008_ambiente_conteudo.sql` |
| `ambiente_aprendizagem_auditoria_trg` | `ambiente_aprendizagem` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250008_ambiente_conteudo.sql` |
| `modulo_auditoria_trg` | `modulo` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250008_ambiente_conteudo.sql` |
| `aula_auditoria_trg` | `aula` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250008_ambiente_conteudo.sql` |
| `material_auditoria_trg` | `material` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250008_ambiente_conteudo.sql` |
| `projeto_escolar_auditoria_trg` | `projeto_escolar` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250009_projetos_escolares.sql` |
| `participacao_projeto_auditoria_trg` | `participacao_projeto` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250009_projetos_escolares.sql` |
| `atuacao_projeto_auditoria_trg` | `atuacao_projeto` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611250009_projetos_escolares.sql` |
| `projeto_escolar_validar_trg` | `projeto_escolar` | BEFORE INSERT/UPDATE | `ead_internal.validar_projeto_escolar` | `202611250010_integridade_projetos.sql` |
| `atuacao_projeto_validar_trg` | `atuacao_projeto` | BEFORE INSERT/UPDATE | `ead_internal.validar_atuacao_projeto` | `202611250010_integridade_projetos.sql` |
| `participacao_projeto_validar_trg` | `participacao_projeto` | BEFORE INSERT/UPDATE | `ead_internal.validar_participacao_projeto` | `202611250010_integridade_projetos.sql` |
| `atuacao_projeto_lider_diferido_trg` | `atuacao_projeto` | AFTER UPDATE/DELETE | `ead_internal.exigir_lider_projeto` | `202611250010_integridade_projetos.sql` |
| `matricula_escolar_proteger_projetos_trg` | `matricula_escolar` | BEFORE UPDATE | `ead_internal.proteger_pais_projeto` | `202611250010_integridade_projetos.sql` |
| `vinculo_profissional_proteger_projetos_trg` | `vinculo_profissional` | BEFORE UPDATE | `ead_internal.proteger_pais_projeto` | `202611250010_integridade_projetos.sql` |
| `escola_proteger_projetos_trg` | `escola` | BEFORE UPDATE | `ead_internal.proteger_pais_projeto` | `202611250010_integridade_projetos.sql` |
| `ano_letivo_proteger_projetos_trg` | `ano_letivo` | BEFORE UPDATE | `ead_internal.proteger_pais_projeto` | `202611250010_integridade_projetos.sql` |
| `ambiente_validar_projeto_trg` | `ambiente_aprendizagem` | BEFORE INSERT/UPDATE | `ead_internal.validar_ambiente_projeto` | `202611250010_integridade_projetos.sql` |
| `projeto_escolar_proteger_estado_trg` | `projeto_escolar` | BEFORE UPDATE | `ead_internal.proteger_estado_projeto` | `202611250011_protecao_estado_projetos.sql` |
| `atividade_auditoria_trg` | `atividade` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260013_atividades_entregas_progresso.sql` |
| `entrega_auditoria_trg` | `entrega` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260013_atividades_entregas_progresso.sql` |
| `progresso_aula_auditoria_trg` | `progresso_aula` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260013_atividades_entregas_progresso.sql` |
| `participacao_ambiente_validar_trg` | `participacao_ambiente` | BEFORE INSERT/UPDATE | `ead_internal.validar_participacao_ambiente` | `202611260014_integridade_atividades.sql` |
| `atividade_validar_trg` | `atividade` | BEFORE INSERT/UPDATE | `ead_internal.validar_atividade` | `202611260014_integridade_atividades.sql` |
| `entrega_validar_trg` | `entrega` | BEFORE INSERT/UPDATE | `ead_internal.validar_entrega` | `202611260014_integridade_atividades.sql` |
| `anexo_entrega_validar_trg` | `anexo_entrega` | BEFORE INSERT/UPDATE/DELETE | `ead_internal.validar_anexo_entrega` | `202611260014_integridade_atividades.sql` |
| `entrega_conteudo_diferido_trg` | `entrega` | AFTER INSERT/UPDATE | `ead_internal.exigir_conteudo_entrega` | `202611260014_integridade_atividades.sql` |
| `anexo_entrega_conteudo_diferido_trg` | `anexo_entrega` | AFTER DELETE | `ead_internal.exigir_conteudo_entrega` | `202611260014_integridade_atividades.sql` |
| `progresso_aula_validar_trg` | `progresso_aula` | BEFORE INSERT/UPDATE | `ead_internal.validar_progresso_aula` | `202611260014_integridade_atividades.sql` |
| `ambiente_proteger_atividades_trg` | `ambiente_aprendizagem` | BEFORE UPDATE | `ead_internal.proteger_pais_atividades` | `202611260014_integridade_atividades.sql` |
| `enturmacao_proteger_ambiente_trg` | `enturmacao` | BEFORE UPDATE | `ead_internal.proteger_pais_atividades` | `202611260014_integridade_atividades.sql` |
| `participacao_projeto_proteger_ambiente_trg` | `participacao_projeto` | BEFORE UPDATE | `ead_internal.proteger_pais_atividades` | `202611260014_integridade_atividades.sql` |
| `aula_proteger_atividades_trg` | `aula` | BEFORE UPDATE | `ead_internal.proteger_pais_atividades` | `202611260014_integridade_atividades.sql` |
| `enturmacao_sem_sobreposicao` | `enturmacao` | BEFORE INSERT/UPDATE | `ead_internal.impedir_sobreposicao_enturmacao` | `202611260015_enturmacao_sem_sobreposicao.sql` |
| `conta_acesso_touch` | `conta_acesso` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260018_contas_papeis_permissoes.sql` |
| `papel_touch` | `papel` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260018_contas_papeis_permissoes.sql` |
| `atribuicao_papel_touch` | `atribuicao_papel` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260018_contas_papeis_permissoes.sql` |
| `conta_acesso_validar` | `conta_acesso` | BEFORE INSERT/UPDATE | `ead_internal.validar_conta_acesso` | `202611260019_integridade_contas_papeis.sql` |
| `aluno_proteger_conta` | `aluno` | BEFORE DELETE | `ead_internal.proteger_perfil_com_conta` | `202611260019_integridade_contas_papeis.sql` |
| `profissional_proteger_conta` | `profissional` | BEFORE DELETE | `ead_internal.proteger_perfil_com_conta` | `202611260019_integridade_contas_papeis.sql` |
| `papel_validar` | `papel` | BEFORE INSERT/UPDATE | `ead_internal.validar_papel` | `202611260019_integridade_contas_papeis.sql` |
| `permissao_validar` | `permissao` | BEFORE INSERT/UPDATE | `ead_internal.validar_permissao` | `202611260019_integridade_contas_papeis.sql` |
| `papel_permissao_validar` | `papel_permissao` | BEFORE INSERT/UPDATE | `ead_internal.validar_papel_permissao` | `202611260019_integridade_contas_papeis.sql` |
| `atribuicao_papel_validar` | `atribuicao_papel` | BEFORE INSERT/UPDATE | `ead_internal.validar_atribuicao_papel` | `202611260019_integridade_contas_papeis.sql` |
| `matricula_proteger_atribuicao` | `matricula_escolar` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `participacao_projeto_proteger_atribuicao` | `participacao_projeto` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `vinculo_proteger_atribuicao` | `vinculo_profissional` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `atuacao_projeto_proteger_atribuicao` | `atuacao_projeto` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `aluno_proteger_atribuicao` | `aluno` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `profissional_proteger_atribuicao` | `profissional` | AFTER UPDATE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `matricula_proteger_atribuicao_exclusao` | `matricula_escolar` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `participacao_projeto_proteger_atribuicao_exclusao` | `participacao_projeto` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `vinculo_proteger_atribuicao_exclusao` | `vinculo_profissional` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `atuacao_projeto_proteger_atribuicao_exclusao` | `atuacao_projeto` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `aluno_proteger_atribuicao_exclusao` | `aluno` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `profissional_proteger_atribuicao_exclusao` | `profissional` | AFTER DELETE | `ead_internal.proteger_origem_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `escola_proteger_rede_atribuicao` | `escola` | BEFORE UPDATE | `ead_internal.proteger_rede_atribuicao` | `202611260019_integridade_contas_papeis.sql` |
| `aula_realizada_auditoria` | `aula_realizada` | BEFORE UPDATE | `ead_internal.manter_auditoria` | `202611260021_frequencia_escolar.sql` |
| `aula_realizada_validar` | `aula_realizada` | BEFORE INSERT/UPDATE | `ead_internal.validar_aula_realizada` | `202611260022_integridade_frequencia.sql` |
| `frequencia_aluno_validar` | `frequencia_aluno` | BEFORE INSERT/UPDATE | `ead_internal.validar_frequencia_aluno` | `202611260022_integridade_frequencia.sql` |
| `alteracao_frequencia_imutavel` | `alteracao_frequencia` | BEFORE UPDATE/DELETE | `ead_internal.proibir_edicao_alteracao_frequencia` | `202611260022_integridade_frequencia.sql` |
| `enturmacao_proteger_frequencia` | `enturmacao` | BEFORE UPDATE | `ead_internal.proteger_pais_frequencia` | `202611260022_integridade_frequencia.sql` |
| `aula_proteger_frequencia` | `aula` | BEFORE UPDATE | `ead_internal.proteger_pais_frequencia` | `202611260022_integridade_frequencia.sql` |
| `ambiente_proteger_frequencia` | `ambiente_aprendizagem` | BEFORE UPDATE | `ead_internal.proteger_pais_frequencia` | `202611260022_integridade_frequencia.sql` |
| `componente_turma_proteger_frequencia` | `turma_componente_curricular` | BEFORE UPDATE | `ead_internal.proteger_pais_frequencia` | `202611260022_integridade_frequencia.sql` |
| `frequencia_aluno_operacao_controlada` | `frequencia_aluno` | BEFORE INSERT/UPDATE/DELETE | `ead_internal.exigir_rotina_frequencia` | `202611260023_registrar_frequencia.sql` |
| `alteracao_frequencia_operacao_controlada` | `alteracao_frequencia` | BEFORE INSERT | `ead_internal.exigir_rotina_frequencia` | `202611260023_registrar_frequencia.sql` |
## Visão e rotina de frequência

`ead_internal.resumo_frequencia_componente` não recebe argumentos nem altera registros. Para cada matrícula e componente, retorna aulas elegíveis e lançadas, minutos elegíveis, lançados e presentes, cobertura e percentual parcial ponderado. Esse resumo operacional não substitui o resultado oficial. A definição está na migração `202611260024_resumo_frequencia.sql`.

`public.registrar_frequencia(p_aula_realizada_id bigint, p_enturmacao_id bigint, p_situacao text, p_motivo text)` retorna o `bigint` da linha de `frequencia_aluno`. A função exige `auth.uid()`, conta ativa e permissão `frequencia.registrar` na escola e no período corretos. Situação atual e histórico são gravados na mesma transação. O papel `anon` não pode executá-la.

O parâmetro de sessão `ead.frequencia_operacao` ajuda a impedir escritas acidentais fora da rotina. Ele não é uma credencial: uma conexão SQL com permissões suficientes consegue definir parâmetros personalizados. A proteção dos clientes depende da revogação de escrita direta nas tabelas e da verificação de identidade e contexto dentro da função `SECURITY DEFINER`. Se futuramente houver nova concessão de escrita direta, essa barreira precisará de outra revisão.

O projeto usa uma função PostgreSQL para essa operação porque ela devolve o identificador do registro. Não há um objeto `CREATE PROCEDURE` separado.

## Conferência no Supabase

A [consulta 032](../sql/tests/032_auditar_catalogo_objetos.sql) conta e identifica os objetos. As três capturas mostram a consulta e seu retorno:

![Catálogo de gatilhos do projeto](../evidencias/supabase-009-auditoria-gatilhos.png)

*Figura 1. Foram encontrados 101 gatilhos, sendo 29 de auditoria.*

![Catálogo de funções do projeto](../evidencias/supabase-009-auditoria-funcoes.png)

*Figura 2. Foram encontradas 37 funções internas e uma pública.*

![Catálogo de visões do projeto](../evidencias/supabase-009-auditoria-visao.png)

*Figura 3. Foi encontrada uma visão interna.*

O [ensaio 033](../sql/tests/033_ensaiar_bloqueio_clientes.sql) rejeitou a leitura direta de `frequencia_aluno` por `anon` e `authenticated` e rejeitou a chamada da função sem conta Auth ativa. Os resultados estão nas capturas [A1 e A2](../evidencias/supabase-010-rls-bloqueio-clientes.png) e [A3](../evidencias/supabase-010-auth-negado-sem-conta.png).

## O que os ensaios cobriram

Passaram 24 casos de atividades, 13 de contas e papéis, seis de enturmação temporal e dez de frequência estrutural. A1 a A3 verificaram o bloqueio inicial. A4 a A10 passaram no SQL Editor com uma conta fictícia existente em `auth.users`, usando papel `authenticated` e claim simulados. Esses casos cobriram escopo escolar, bloqueio da conta, correção de situação e dois eventos no histórico. O [script 036](../sql/tests/036_ensaiar_auth_frequencia.sql) terminou com `ROLLBACK`; a [consulta 037](../sql/tests/037_conferir_rollback_auth.sql) encontrou zero dados acadêmicos fictícios persistidos. As capturas mostram o [resultado dos sete casos](../evidencias/supabase-012-auth-a4-a10.png) e a [conferência após a reversão](../evidencias/supabase-013-auth-rollback-conferido.png).

Em duas conexões, o [ensaio 035](../sql/tests/035_ensaiar_bloqueio_concorrente.sql) mostrou a [mesma chave consultiva ocupada](../evidencias/supabase-011-bloqueio-concorrente.png) e uma [chave diferente livre](../evidencias/supabase-011-bloqueio-liberado.png). Isso verifica o mecanismo de bloqueio, não duas chamadas completas de `registrar_frequencia`. Login com JWT real pela API e concorrência da operação completa não foram ensaiados.
