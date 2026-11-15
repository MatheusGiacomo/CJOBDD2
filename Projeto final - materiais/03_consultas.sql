-- =====================================================================
--  SISTEMA DE GESTÃO HOSPITALAR (SGH) - 30 consultas SQL
--  Executar após 01_criacao_banco.sql e 02_insercao_dados.sql
-- =====================================================================

-- Consulta 01: Consultas realizadas em outubro de 2026
-- Recursos: INNER JOIN com várias tabelas
SELECT TO_CHAR(c.data_hora, 'DD/MM/YYYY HH24:MI') AS data_hora,
       p.nome        AS paciente,
       m.nome        AS medico,
       e.nome        AS especialidade,
       c.diagnostico
  FROM consulta c
  INNER JOIN paciente p      ON p.id_paciente = c.id_paciente
  INNER JOIN medico m        ON m.id_medico = c.id_medico
  INNER JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE c.status = 'Realizada'
   AND c.data_hora >= '2026-10-01' AND c.data_hora < '2026-11-01'
 ORDER BY c.data_hora
 LIMIT 20;

-- Consulta 02: Quantidade de pacientes por convênio, incluindo particulares
-- Recursos: LEFT JOIN, COALESCE, GROUP BY
SELECT COALESCE(cv.nome, 'Particular') AS convenio,
       COUNT(p.id_paciente)              AS qtd_pacientes
  FROM paciente p
  LEFT JOIN convenio cv ON cv.id_convenio = p.id_convenio
 GROUP BY COALESCE(cv.nome, 'Particular')
 ORDER BY qtd_pacientes DESC;

-- Consulta 03: Produtividade dos médicos
-- Recursos: LEFT JOIN, COUNT com FILTER
SELECT m.nome,
       e.nome AS especialidade,
       COUNT(c.id_consulta) FILTER (WHERE c.status = 'Realizada') AS realizadas,
       COUNT(c.id_consulta) FILTER (WHERE c.status = 'Cancelada') AS canceladas,
       COUNT(c.id_consulta) FILTER (WHERE c.status = 'Agendada')  AS agendadas
  FROM medico m
  JOIN especialidade e  ON e.id_especialidade = m.id_especialidade
  LEFT JOIN consulta c  ON c.id_medico = m.id_medico
 GROUP BY m.id_medico, m.nome, e.nome
 ORDER BY realizadas DESC, m.nome;

-- Consulta 04: Especialidades com faturamento acima de R$ 4.000,00
-- Recursos: GROUP BY, HAVING, SUM, AVG
SELECT e.nome                  AS especialidade,
       COUNT(*)                AS consultas,
       SUM(c.valor)            AS faturamento,
       ROUND(AVG(c.valor), 2)  AS ticket_medio
  FROM consulta c
  JOIN medico m        ON m.id_medico = c.id_medico
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE c.status = 'Realizada'
 GROUP BY e.nome
HAVING SUM(c.valor) > 4000
 ORDER BY faturamento DESC;

-- Consulta 05: Receita mensal do hospital por origem
-- Recursos: DATE_TRUNC, SUM com CASE
SELECT TO_CHAR(DATE_TRUNC('month', data_pagamento), 'MM/YYYY') AS mes,
       SUM(CASE WHEN id_consulta   IS NOT NULL THEN valor_total ELSE 0 END) AS consultas,
       SUM(CASE WHEN id_internacao IS NOT NULL THEN valor_total ELSE 0 END) AS internacoes,
       SUM(valor_total) AS total
  FROM pagamento
 WHERE EXTRACT(YEAR FROM data_pagamento) = 2026
 GROUP BY DATE_TRUNC('month', data_pagamento)
 ORDER BY DATE_TRUNC('month', data_pagamento);

-- Consulta 06: Pacientes idosos e quantidade de atendimentos
-- Recursos: Função definida pelo usuário, subconsulta escalar
SELECT p.nome,
       fn_idade(p.data_nascimento) AS idade,
       (SELECT COUNT(*) FROM consulta c
         WHERE c.id_paciente = p.id_paciente AND c.status = 'Realizada') AS consultas,
       (SELECT COUNT(*) FROM internacao i
         WHERE i.id_paciente = p.id_paciente)                           AS internacoes
  FROM paciente p
 WHERE fn_idade(p.data_nascimento) >= 65
 ORDER BY idade DESC;

-- Consulta 07: Médicos com salário acima da média
-- Recursos: Subconsulta no WHERE e no SELECT
SELECT m.nome,
       e.nome    AS especialidade,
       m.salario,
       ROUND(m.salario - (SELECT AVG(salario) FROM medico), 2) AS acima_da_media
  FROM medico m
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE m.salario > (SELECT AVG(salario) FROM medico)
 ORDER BY m.salario DESC;

-- Consulta 08: Pacientes que já passaram pela UTI
-- Recursos: Subconsulta com IN (aninhada)
SELECT p.nome, p.tipo_sanguineo, p.cidade
  FROM paciente p
 WHERE p.id_paciente IN (SELECT i.id_paciente
                           FROM internacao i
                          WHERE i.id_quarto IN (SELECT id_quarto
                                                  FROM quarto
                                                 WHERE tipo = 'UTI'))
 ORDER BY p.nome;

-- Consulta 09: Exames e medicamentos nunca utilizados
-- Recursos: NOT EXISTS, UNION ALL
SELECT 'Exame' AS tipo_item, e.nome
  FROM exame e
 WHERE NOT EXISTS (SELECT 1 FROM solicitacao_exame s WHERE s.id_exame = e.id_exame)
UNION ALL
SELECT 'Medicamento', md.nome
  FROM medicamento md
 WHERE NOT EXISTS (SELECT 1 FROM item_prescricao ip
                    WHERE ip.id_medicamento = md.id_medicamento)
 ORDER BY 1, 2;

-- Consulta 10: Médicos que prescreveram medicamentos controlados
-- Recursos: EXISTS, subconsulta correlacionada
SELECT m.nome, m.crm, e.nome AS especialidade
  FROM medico m
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE EXISTS (SELECT 1
                 FROM consulta c
                 JOIN prescricao pr      ON pr.id_consulta = c.id_consulta
                 JOIN item_prescricao ip ON ip.id_prescricao = pr.id_prescricao
                 JOIN medicamento md     ON md.id_medicamento = ip.id_medicamento
                WHERE c.id_medico = m.id_medico
                  AND md.controlado)
 ORDER BY m.nome;

-- Consulta 11: Consultas com valor acima da média da própria especialidade
-- Recursos: Subconsulta correlacionada
SELECT c.id_consulta,
       e.nome   AS especialidade,
       c.tipo,
       c.valor
  FROM consulta c
  JOIN medico m        ON m.id_medico = c.id_medico
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE c.status = 'Realizada'
   AND c.valor > (SELECT AVG(c2.valor)
                    FROM consulta c2
                    JOIN medico m2 ON m2.id_medico = c2.id_medico
                   WHERE m2.id_especialidade = m.id_especialidade
                     AND c2.status = 'Realizada')
 ORDER BY c.valor DESC, c.id_consulta
 LIMIT 20;

-- Consulta 12: Distribuição dos pacientes por faixa etária e sexo
-- Recursos: CASE, agregação condicional
SELECT CASE
         WHEN fn_idade(data_nascimento) < 12 THEN '1. Criança (0-11)'
         WHEN fn_idade(data_nascimento) < 18 THEN '2. Adolescente (12-17)'
         WHEN fn_idade(data_nascimento) < 60 THEN '3. Adulto (18-59)'
         ELSE '4. Idoso (60+)'
       END AS faixa_etaria,
       COUNT(*) FILTER (WHERE sexo = 'F') AS feminino,
       COUNT(*) FILTER (WHERE sexo = 'M') AS masculino,
       COUNT(*) AS total
  FROM paciente
 GROUP BY faixa_etaria
 ORDER BY faixa_etaria;

-- Consulta 13: Taxa de ocupação por departamento
-- Recursos: VIEW, agregação, cálculo percentual
SELECT departamento,
       SUM(capacidade)      AS leitos,
       SUM(leitos_ocupados) AS ocupados,
       ROUND(100.0 * SUM(leitos_ocupados) / SUM(capacidade), 1) AS taxa_ocupacao
  FROM vw_ocupacao_quartos
 GROUP BY departamento
 ORDER BY taxa_ocupacao DESC, departamento;

-- Consulta 14: Pacientes internados no momento
-- Recursos: Funções de data, função PL/pgSQL
SELECT p.nome            AS paciente,
       q.numero || ' (' || q.tipo || ')' AS quarto,
       m.nome            AS medico_responsavel,
       i.motivo,
       CURRENT_DATE - i.data_entrada::DATE AS dias,
       fn_valor_internacao(i.id_internacao) AS valor_parcial
  FROM internacao i
  JOIN paciente p ON p.id_paciente = i.id_paciente
  JOIN quarto q   ON q.id_quarto = i.id_quarto
  JOIN medico m   ON m.id_medico = i.id_medico
 WHERE i.data_alta IS NULL
 ORDER BY i.data_entrada;

-- Consulta 15: Os 10 medicamentos mais prescritos
-- Recursos: JOIN, COUNT, SUM, LIMIT
SELECT md.nome,
       COUNT(*)           AS prescricoes,
       SUM(ip.quantidade) AS unidades,
       md.estoque         AS estoque_atual
  FROM item_prescricao ip
  JOIN medicamento md ON md.id_medicamento = ip.id_medicamento
 GROUP BY md.id_medicamento, md.nome, md.estoque
 ORDER BY prescricoes DESC, unidades DESC
 LIMIT 10;

-- Consulta 16: Prescrições com lista de medicamentos e custo estimado
-- Recursos: STRING_AGG, expressões aritméticas
SELECT pr.id_prescricao,
       p.nome AS paciente,
       STRING_AGG(md.nome, ', ' ORDER BY md.nome) AS medicamentos,
       SUM(ip.quantidade * md.preco_unitario)     AS custo_estimado
  FROM prescricao pr
  JOIN consulta c         ON c.id_consulta = pr.id_consulta
  JOIN paciente p         ON p.id_paciente = c.id_paciente
  JOIN item_prescricao ip ON ip.id_prescricao = pr.id_prescricao
  JOIN medicamento md     ON md.id_medicamento = ip.id_medicamento
 GROUP BY pr.id_prescricao, p.nome
 ORDER BY custo_estimado DESC
 LIMIT 15;

-- Consulta 17: Exames pendentes e data prevista do resultado
-- Recursos: Aritmética de datas, JOIN
SELECT TO_CHAR(s.data_solicitacao, 'DD/MM/YYYY') AS solicitado_em,
       p.nome  AS paciente,
       ex.nome AS exame,
       TO_CHAR(s.data_solicitacao + ex.prazo_resultado_dias, 'DD/MM/YYYY') AS previsao
  FROM solicitacao_exame s
  JOIN exame ex   ON ex.id_exame = s.id_exame
  JOIN consulta c ON c.id_consulta = s.id_consulta
  JOIN paciente p ON p.id_paciente = c.id_paciente
 WHERE s.status = 'Solicitado'
 ORDER BY s.data_solicitacao, p.nome;

-- Consulta 18: Tempo médio para realização dos exames por tipo
-- Recursos: AVG sobre diferença de datas
SELECT ex.tipo,
       COUNT(*)                                                   AS realizados,
       ROUND(AVG(s.data_realizacao - s.data_solicitacao), 1)      AS media_dias,
       SUM(ex.preco)                                              AS valor_total
  FROM solicitacao_exame s
  JOIN exame ex ON ex.id_exame = s.id_exame
 WHERE s.status = 'Realizado'
 GROUP BY ex.tipo
 ORDER BY realizados DESC;

-- Consulta 19: Tempo médio de permanência por motivo de internação
-- Recursos: INTERVAL, EXTRACT, MIN/MAX/AVG
SELECT motivo,
       COUNT(*) AS casos,
       ROUND(AVG(EXTRACT(EPOCH FROM data_alta - data_entrada) / 86400), 1) AS media_dias,
       ROUND(MIN(EXTRACT(EPOCH FROM data_alta - data_entrada) / 86400), 1) AS minimo,
       ROUND(MAX(EXTRACT(EPOCH FROM data_alta - data_entrada) / 86400), 1) AS maximo
  FROM internacao
 WHERE data_alta IS NOT NULL
 GROUP BY motivo
 ORDER BY media_dias DESC;

-- Consulta 20: Ranking dos pacientes que mais geraram receita
-- Recursos: Função de janela RANK(), COALESCE
SELECT RANK() OVER (ORDER BY SUM(pg.valor_total) DESC) AS posicao,
       p.nome,
       SUM(pg.valor_total)    AS total,
       SUM(pg.valor_convenio) AS pago_convenio,
       SUM(pg.valor_paciente) AS pago_paciente
  FROM pagamento pg
  LEFT JOIN consulta c   ON c.id_consulta = pg.id_consulta
  LEFT JOIN internacao i ON i.id_internacao = pg.id_internacao
  JOIN paciente p        ON p.id_paciente = COALESCE(c.id_paciente, i.id_paciente)
 GROUP BY p.id_paciente, p.nome
 ORDER BY posicao
 LIMIT 10;

-- Consulta 21: Consultas por mês com total acumulado
-- Recursos: Função de janela SUM() OVER (ORDER BY)
SELECT TO_CHAR(DATE_TRUNC('month', data_hora), 'MM/YYYY') AS mes,
       COUNT(*) AS consultas,
       SUM(COUNT(*)) OVER (ORDER BY DATE_TRUNC('month', data_hora)) AS acumulado
  FROM consulta
 WHERE status = 'Realizada'
 GROUP BY DATE_TRUNC('month', data_hora)
 ORDER BY DATE_TRUNC('month', data_hora);

-- Consulta 22: Intervalo entre consultas consecutivas do mesmo paciente
-- Recursos: Função de janela LAG(), PARTITION BY
SELECT p.nome,
       TO_CHAR(x.data_hora, 'DD/MM/YYYY')     AS consulta,
       TO_CHAR(x.anterior, 'DD/MM/YYYY')      AS anterior,
       x.data_hora::DATE - x.anterior::DATE   AS dias_desde_anterior
  FROM (SELECT id_paciente, data_hora,
               LAG(data_hora) OVER (PARTITION BY id_paciente
                                    ORDER BY data_hora) AS anterior
          FROM consulta
         WHERE status = 'Realizada') x
  JOIN paciente p ON p.id_paciente = x.id_paciente
 WHERE x.anterior IS NOT NULL
 ORDER BY p.nome, x.data_hora
 LIMIT 20;

-- Consulta 23: Diagnósticos mais frequentes e percentual sobre o total
-- Recursos: CTE (WITH), função de janela
WITH diag AS (
    SELECT cid, diagnostico, COUNT(*) AS ocorrencias
      FROM consulta
     WHERE status = 'Realizada'
     GROUP BY cid, diagnostico
)
SELECT cid,
       diagnostico,
       ocorrencias,
       ROUND(100.0 * ocorrencias / SUM(ocorrencias) OVER (), 2) AS percentual
  FROM diag
 ORDER BY ocorrencias DESC, cid
 LIMIT 15;

-- Consulta 24: Equipe profissional da UTI
-- Recursos: UNION
SELECT 'Médico(a)' AS cargo, m.nome, 'CRM ' || m.crm || '/' || m.uf_crm AS registro
  FROM medico m
  JOIN departamento d ON d.id_departamento = m.id_departamento
 WHERE d.nome = 'Unidade de Terapia Intensiva'
UNION
SELECT 'Enfermeiro(a)', en.nome, 'COREN ' || en.coren || ' - ' || en.turno
  FROM enfermeiro en
  JOIN departamento d ON d.id_departamento = en.id_departamento
 WHERE d.nome = 'Unidade de Terapia Intensiva'
 ORDER BY cargo DESC, nome;

-- Consulta 25: Taxa de cancelamento de consultas por especialidade
-- Recursos: CASE, NULLIF, percentual
SELECT e.nome AS especialidade,
       COUNT(*) AS total,
       SUM(CASE WHEN c.status = 'Cancelada' THEN 1 ELSE 0 END) AS canceladas,
       ROUND(100.0 * SUM(CASE WHEN c.status = 'Cancelada' THEN 1 ELSE 0 END)
             / NULLIF(COUNT(*), 0), 1) AS taxa_cancelamento
  FROM consulta c
  JOIN medico m        ON m.id_medico = c.id_medico
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade
 WHERE c.status IN ('Realizada', 'Cancelada')
 GROUP BY e.nome
 ORDER BY taxa_cancelamento DESC, e.nome;

-- Consulta 26: Próximas consultas agendadas
-- Recursos: VIEW, formatação de datas
SELECT TO_CHAR(data_hora, 'DD/MM/YYYY HH24:MI') AS horario,
       CASE EXTRACT(DOW FROM data_hora)
            WHEN 1 THEN 'Segunda' WHEN 2 THEN 'Terça'  WHEN 3 THEN 'Quarta'
            WHEN 4 THEN 'Quinta'  WHEN 5 THEN 'Sexta'  ELSE 'Fim de semana'
       END AS dia,
       paciente, medico, especialidade
  FROM vw_agenda_consultas
 WHERE status = 'Agendada'
 ORDER BY data_hora;

-- Consulta 27: Participação dos convênios no faturamento
-- Recursos: Múltiplos LEFT JOIN, COALESCE, percentual
SELECT COALESCE(cv.nome, 'Particular') AS convenio,
       COUNT(*)               AS pagamentos,
       SUM(pg.valor_total)    AS faturado,
       SUM(pg.valor_convenio) AS pago_operadora,
       ROUND(100.0 * SUM(pg.valor_convenio) / SUM(pg.valor_total), 1) AS perc_coberto
  FROM pagamento pg
  LEFT JOIN consulta c   ON c.id_consulta = pg.id_consulta
  LEFT JOIN internacao i ON i.id_internacao = pg.id_internacao
  JOIN paciente p        ON p.id_paciente = COALESCE(c.id_paciente, i.id_paciente)
  LEFT JOIN convenio cv  ON cv.id_convenio = p.id_convenio
 GROUP BY COALESCE(cv.nome, 'Particular')
 ORDER BY faturado DESC;

-- Consulta 28: Carga de trabalho dos enfermeiros
-- Recursos: Relacionamento N:N, LEFT JOIN, FILTER
SELECT en.nome,
       en.turno,
       d.nome AS departamento,
       COUNT(ie.id_internacao)                                  AS internacoes,
       COUNT(ie.id_internacao) FILTER (WHERE i.data_alta IS NULL) AS em_andamento
  FROM enfermeiro en
  JOIN departamento d                ON d.id_departamento = en.id_departamento
  LEFT JOIN internacao_enfermeiro ie ON ie.id_enfermeiro = en.id_enfermeiro
  LEFT JOIN internacao i             ON i.id_internacao = ie.id_internacao
 GROUP BY en.id_enfermeiro, en.nome, en.turno, d.nome
 ORDER BY internacoes DESC, en.nome;

-- Consulta 29: Medicamentos com estoque crítico
-- Recursos: Subconsulta no FROM (tabela derivada)
SELECT md.nome,
       md.estoque,
       COALESCE(d.dispensado, 0)              AS dispensado,
       md.estoque * md.preco_unitario         AS valor_em_estoque,
       CASE WHEN md.controlado THEN 'Sim' ELSE 'Não' END AS controlado
  FROM medicamento md
  LEFT JOIN (SELECT id_medicamento, SUM(quantidade) AS dispensado
               FROM item_prescricao
              GROUP BY id_medicamento) d ON d.id_medicamento = md.id_medicamento
 WHERE md.estoque < 200
 ORDER BY md.estoque;

-- Consulta 30: Consultas realizadas sem pagamento registrado
-- Recursos: LEFT JOIN com IS NULL (anti-join)
SELECT c.id_consulta,
       TO_CHAR(c.data_hora, 'DD/MM/YYYY') AS data,
       p.nome     AS paciente,
       p.telefone,
       COALESCE(cv.nome, 'Particular') AS convenio,
       c.valor
  FROM consulta c
  JOIN paciente p       ON p.id_paciente = c.id_paciente
  LEFT JOIN convenio cv ON cv.id_convenio = p.id_convenio
  LEFT JOIN pagamento pg ON pg.id_consulta = c.id_consulta
 WHERE c.status = 'Realizada'
   AND pg.id_pagamento IS NULL
   AND c.valor > 0
 ORDER BY c.data_hora;
