-- =====================================================================
--  SGH - Testes dos gatilhos e do procedimento armazenado
--  (os testes 1 e 3 usam ROLLBACK e não alteram a base;
--   o teste 2 deve terminar com erro: quarto lotado)
-- =====================================================================

-- Teste 1: Gatilho trg_baixa_estoque
BEGIN;
SELECT nome, estoque FROM medicamento WHERE id_medicamento = 1;
INSERT INTO item_prescricao (id_prescricao, id_medicamento, quantidade, posologia, duracao_dias)
VALUES (140, 1, 5, '1 comprimido de 6 em 6 horas se dor ou febre', 5);
SELECT nome, estoque FROM medicamento WHERE id_medicamento = 1;
ROLLBACK;


-- Teste 2: Gatilho trg_verifica_lotacao (erro esperado)
INSERT INTO internacao (id_paciente, id_quarto, id_medico, data_entrada, motivo, cid)
VALUES (1, (SELECT id_quarto FROM quarto WHERE numero = '503'), 17,
        CURRENT_TIMESTAMP, 'Insuficiência respiratória', 'J96.0');


-- Teste 3: Procedimento sp_dar_alta
BEGIN;
CALL sp_dar_alta(37, 'Cartão de Crédito');
SELECT id_internacao, TO_CHAR(data_alta, 'DD/MM/YYYY') AS alta FROM internacao WHERE id_internacao = 37;
SELECT id_internacao, valor_total, valor_convenio, valor_paciente, forma_pagamento
  FROM pagamento WHERE id_internacao = 37;
ROLLBACK;

