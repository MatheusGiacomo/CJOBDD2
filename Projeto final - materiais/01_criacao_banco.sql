-- =====================================================================
--  SISTEMA DE GESTÃO HOSPITALAR (SGH)
--  Script de criação do banco de dados (modelo físico) - PostgreSQL 16
--  Disciplina: Banco de Dados 2 (CJOBDD2) - IFSP Campos do Jordão
-- =====================================================================

-- Criação do banco (executar conectado ao banco "postgres")
-- DROP DATABASE IF EXISTS hospital;
-- CREATE DATABASE hospital ENCODING 'UTF8';
-- \c hospital

-- ---------------------------------------------------------------------
-- 1. Tabelas de apoio (cadastros básicos)
-- ---------------------------------------------------------------------
CREATE TABLE convenio (
    id_convenio          SERIAL        PRIMARY KEY,
    nome                 VARCHAR(80)   NOT NULL UNIQUE,
    cnpj                 CHAR(18)      NOT NULL UNIQUE,
    telefone             VARCHAR(15),
    percentual_cobertura NUMERIC(5,2)  NOT NULL
        CHECK (percentual_cobertura BETWEEN 0 AND 100)
);

CREATE TABLE departamento (
    id_departamento SERIAL       PRIMARY KEY,
    nome            VARCHAR(60)  NOT NULL UNIQUE,
    andar           SMALLINT     NOT NULL CHECK (andar >= 0),
    ramal           VARCHAR(6)   NOT NULL
);

CREATE TABLE especialidade (
    id_especialidade    SERIAL        PRIMARY KEY,
    nome                VARCHAR(60)   NOT NULL UNIQUE,
    descricao           VARCHAR(200),
    valor_consulta_base NUMERIC(10,2) NOT NULL CHECK (valor_consulta_base > 0)
);

CREATE TABLE paciente (
    id_paciente        SERIAL        PRIMARY KEY,
    nome               VARCHAR(100)  NOT NULL,
    cpf                CHAR(14)      NOT NULL UNIQUE,
    data_nascimento    DATE          NOT NULL,
    sexo               CHAR(1)       NOT NULL CHECK (sexo IN ('M','F')),
    tipo_sanguineo     VARCHAR(3)
        CHECK (tipo_sanguineo IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    telefone           VARCHAR(15),
    email              VARCHAR(100),
    logradouro         VARCHAR(120),
    cidade             VARCHAR(60)   NOT NULL,
    uf                 CHAR(2)       NOT NULL,
    cep                CHAR(9),
    id_convenio        INTEGER       REFERENCES convenio (id_convenio),
    numero_carteirinha VARCHAR(20),
    data_cadastro      DATE          NOT NULL DEFAULT CURRENT_DATE,
    -- paciente particular não tem carteirinha; conveniado deve ter
    CONSTRAINT ck_paciente_convenio CHECK (
        (id_convenio IS NULL AND numero_carteirinha IS NULL) OR
        (id_convenio IS NOT NULL AND numero_carteirinha IS NOT NULL))
);

-- ---------------------------------------------------------------------
-- 2. Profissionais e estrutura física
-- ---------------------------------------------------------------------
CREATE TABLE medico (
    id_medico        SERIAL        PRIMARY KEY,
    nome             VARCHAR(100)  NOT NULL,
    crm              VARCHAR(10)   NOT NULL,
    uf_crm           CHAR(2)       NOT NULL,
    telefone         VARCHAR(15),
    email            VARCHAR(100),
    data_admissao    DATE          NOT NULL,
    salario          NUMERIC(10,2) NOT NULL CHECK (salario > 0),
    ativo            BOOLEAN       NOT NULL DEFAULT TRUE,
    id_especialidade INTEGER       NOT NULL REFERENCES especialidade (id_especialidade),
    id_departamento  INTEGER       NOT NULL REFERENCES departamento (id_departamento),
    CONSTRAINT uq_medico_crm UNIQUE (crm, uf_crm)
);

CREATE TABLE enfermeiro (
    id_enfermeiro   SERIAL        PRIMARY KEY,
    nome            VARCHAR(100)  NOT NULL,
    coren           VARCHAR(12)   NOT NULL UNIQUE,
    turno           VARCHAR(5)    NOT NULL CHECK (turno IN ('Manhã','Tarde','Noite')),
    data_admissao   DATE          NOT NULL,
    salario         NUMERIC(10,2) NOT NULL CHECK (salario > 0),
    id_departamento INTEGER       NOT NULL REFERENCES departamento (id_departamento)
);

CREATE TABLE quarto (
    id_quarto       SERIAL        PRIMARY KEY,
    numero          VARCHAR(5)    NOT NULL UNIQUE,
    tipo            VARCHAR(12)   NOT NULL CHECK (tipo IN ('Enfermaria','Apartamento','UTI')),
    capacidade      SMALLINT      NOT NULL CHECK (capacidade > 0),
    valor_diaria    NUMERIC(10,2) NOT NULL CHECK (valor_diaria > 0),
    id_departamento INTEGER       NOT NULL REFERENCES departamento (id_departamento)
);

-- ---------------------------------------------------------------------
-- 3. Atendimentos
-- ---------------------------------------------------------------------
CREATE TABLE consulta (
    id_consulta SERIAL        PRIMARY KEY,
    id_paciente INTEGER       NOT NULL REFERENCES paciente (id_paciente),
    id_medico   INTEGER       NOT NULL REFERENCES medico (id_medico),
    data_hora   TIMESTAMP     NOT NULL,
    tipo        VARCHAR(10)   NOT NULL CHECK (tipo IN ('Primeira','Retorno','Urgência')),
    status      VARCHAR(10)   NOT NULL DEFAULT 'Agendada'
        CHECK (status IN ('Agendada','Realizada','Cancelada')),
    valor       NUMERIC(10,2) NOT NULL CHECK (valor >= 0),
    diagnostico VARCHAR(200),
    cid         VARCHAR(6),
    -- um médico não pode ter duas consultas no mesmo horário
    CONSTRAINT uq_consulta_medico_horario UNIQUE (id_medico, data_hora)
);

CREATE TABLE internacao (
    id_internacao SERIAL       PRIMARY KEY,
    id_paciente   INTEGER      NOT NULL REFERENCES paciente (id_paciente),
    id_quarto     INTEGER      NOT NULL REFERENCES quarto (id_quarto),
    id_medico     INTEGER      NOT NULL REFERENCES medico (id_medico),
    data_entrada  TIMESTAMP    NOT NULL,
    data_alta     TIMESTAMP,
    motivo        VARCHAR(200) NOT NULL,
    cid           VARCHAR(6),
    CONSTRAINT ck_internacao_datas CHECK (data_alta IS NULL OR data_alta >= data_entrada)
);

-- Relacionamento N:N entre internação e enfermeiro
CREATE TABLE internacao_enfermeiro (
    id_internacao   INTEGER NOT NULL REFERENCES internacao (id_internacao) ON DELETE CASCADE,
    id_enfermeiro   INTEGER NOT NULL REFERENCES enfermeiro (id_enfermeiro),
    data_designacao DATE    NOT NULL,
    PRIMARY KEY (id_internacao, id_enfermeiro)
);

-- ---------------------------------------------------------------------
-- 4. Medicamentos, prescrições e exames
-- ---------------------------------------------------------------------
CREATE TABLE medicamento (
    id_medicamento  SERIAL        PRIMARY KEY,
    nome            VARCHAR(80)   NOT NULL UNIQUE,
    principio_ativo VARCHAR(80)   NOT NULL,
    fabricante      VARCHAR(60)   NOT NULL,
    apresentacao    VARCHAR(60)   NOT NULL,
    preco_unitario  NUMERIC(10,2) NOT NULL CHECK (preco_unitario > 0),
    estoque         INTEGER       NOT NULL DEFAULT 0 CHECK (estoque >= 0),
    controlado      BOOLEAN       NOT NULL DEFAULT FALSE
);

CREATE TABLE prescricao (
    id_prescricao SERIAL       PRIMARY KEY,
    id_consulta   INTEGER      NOT NULL REFERENCES consulta (id_consulta),
    data_emissao  DATE         NOT NULL,
    validade_dias SMALLINT     NOT NULL DEFAULT 30 CHECK (validade_dias > 0),
    observacoes   VARCHAR(200)
);

-- Relacionamento N:N entre prescrição e medicamento
CREATE TABLE item_prescricao (
    id_prescricao  INTEGER      NOT NULL REFERENCES prescricao (id_prescricao) ON DELETE CASCADE,
    id_medicamento INTEGER      NOT NULL REFERENCES medicamento (id_medicamento),
    quantidade     SMALLINT     NOT NULL CHECK (quantidade > 0),
    posologia      VARCHAR(120) NOT NULL,
    duracao_dias   SMALLINT     NOT NULL CHECK (duracao_dias > 0),
    PRIMARY KEY (id_prescricao, id_medicamento)
);

CREATE TABLE exame (
    id_exame             SERIAL        PRIMARY KEY,
    nome                 VARCHAR(80)   NOT NULL UNIQUE,
    tipo                 VARCHAR(12)   NOT NULL
        CHECK (tipo IN ('Laboratorial','Imagem','Cardiológico')),
    preco                NUMERIC(10,2) NOT NULL CHECK (preco > 0),
    prazo_resultado_dias SMALLINT      NOT NULL CHECK (prazo_resultado_dias >= 0)
);

CREATE TABLE solicitacao_exame (
    id_solicitacao   SERIAL       PRIMARY KEY,
    id_consulta      INTEGER      NOT NULL REFERENCES consulta (id_consulta),
    id_exame         INTEGER      NOT NULL REFERENCES exame (id_exame),
    data_solicitacao DATE         NOT NULL,
    data_realizacao  DATE,
    status           VARCHAR(10)  NOT NULL DEFAULT 'Solicitado'
        CHECK (status IN ('Solicitado','Realizado','Cancelado')),
    resultado        VARCHAR(200),
    CONSTRAINT ck_solicitacao_datas
        CHECK (data_realizacao IS NULL OR data_realizacao >= data_solicitacao)
);

-- ---------------------------------------------------------------------
-- 5. Financeiro
-- ---------------------------------------------------------------------
CREATE TABLE pagamento (
    id_pagamento    SERIAL        PRIMARY KEY,
    id_consulta     INTEGER       UNIQUE REFERENCES consulta (id_consulta),
    id_internacao   INTEGER       UNIQUE REFERENCES internacao (id_internacao),
    valor_total     NUMERIC(10,2) NOT NULL CHECK (valor_total >= 0),
    valor_convenio  NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (valor_convenio >= 0),
    valor_paciente  NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (valor_paciente >= 0),
    data_pagamento  DATE          NOT NULL,
    forma_pagamento VARCHAR(20)   NOT NULL
        CHECK (forma_pagamento IN ('Dinheiro','Cartão de Crédito',
                                   'Cartão de Débito','PIX','Convênio')),
    -- o pagamento refere-se a uma consulta OU a uma internação (nunca ambos)
    CONSTRAINT ck_pagamento_origem CHECK ((id_consulta IS NULL) <> (id_internacao IS NULL)),
    CONSTRAINT ck_pagamento_soma   CHECK (valor_convenio + valor_paciente = valor_total)
);

-- ---------------------------------------------------------------------
-- 6. Índices para chaves estrangeiras e colunas muito consultadas
-- ---------------------------------------------------------------------
CREATE INDEX idx_paciente_nome          ON paciente (nome);
CREATE INDEX idx_paciente_convenio      ON paciente (id_convenio);
CREATE INDEX idx_medico_especialidade   ON medico (id_especialidade);
CREATE INDEX idx_consulta_paciente      ON consulta (id_paciente);
CREATE INDEX idx_consulta_data          ON consulta (data_hora);
CREATE INDEX idx_internacao_paciente    ON internacao (id_paciente);
CREATE INDEX idx_internacao_quarto      ON internacao (id_quarto);
CREATE INDEX idx_prescricao_consulta    ON prescricao (id_consulta);
CREATE INDEX idx_solicitacao_consulta   ON solicitacao_exame (id_consulta);

-- ---------------------------------------------------------------------
-- 7. Funções
-- ---------------------------------------------------------------------
-- Idade (em anos completos) a partir da data de nascimento
CREATE OR REPLACE FUNCTION fn_idade(p_nascimento DATE)
RETURNS INTEGER AS $$
    SELECT EXTRACT(YEAR FROM AGE(CURRENT_DATE, p_nascimento))::INTEGER;
$$ LANGUAGE sql STABLE;

-- Valor de uma internação: diárias x valor da diária do quarto
-- (internação em andamento é calculada até o momento atual)
CREATE OR REPLACE FUNCTION fn_valor_internacao(p_id_internacao INTEGER)
RETURNS NUMERIC(10,2) AS $$
DECLARE
    v_dias   INTEGER;
    v_diaria NUMERIC(10,2);
BEGIN
    SELECT GREATEST(1, CEIL(EXTRACT(EPOCH FROM
               (COALESCE(i.data_alta, CURRENT_TIMESTAMP) - i.data_entrada)) / 86400))::INTEGER,
           q.valor_diaria
      INTO v_dias, v_diaria
      FROM internacao i
      JOIN quarto q ON q.id_quarto = i.id_quarto
     WHERE i.id_internacao = p_id_internacao;

    RETURN v_dias * v_diaria;
END;
$$ LANGUAGE plpgsql STABLE;

-- ---------------------------------------------------------------------
-- 8. Triggers
-- ---------------------------------------------------------------------
-- 8.1 Baixa automática de estoque ao prescrever um medicamento
CREATE OR REPLACE FUNCTION fn_trg_baixa_estoque()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE medicamento
       SET estoque = estoque - NEW.quantidade
     WHERE id_medicamento = NEW.id_medicamento;
    -- o CHECK (estoque >= 0) impede estoque negativo
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_baixa_estoque
AFTER INSERT ON item_prescricao
FOR EACH ROW EXECUTE FUNCTION fn_trg_baixa_estoque();

-- 8.2 Impede internar paciente em quarto já lotado
CREATE OR REPLACE FUNCTION fn_trg_verifica_lotacao()
RETURNS TRIGGER AS $$
DECLARE
    v_ocupados   INTEGER;
    v_capacidade SMALLINT;
    v_numero     VARCHAR(5);
BEGIN
    IF NEW.data_alta IS NULL THEN
        SELECT capacidade, numero INTO v_capacidade, v_numero
          FROM quarto WHERE id_quarto = NEW.id_quarto;
        SELECT COUNT(*) INTO v_ocupados
          FROM internacao
         WHERE id_quarto = NEW.id_quarto AND data_alta IS NULL
           AND id_internacao <> COALESCE(NEW.id_internacao, -1);
        IF v_ocupados >= v_capacidade THEN
            RAISE EXCEPTION 'Quarto % está lotado (capacidade %).', v_numero, v_capacidade;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_verifica_lotacao
BEFORE INSERT OR UPDATE OF id_quarto, data_alta ON internacao
FOR EACH ROW EXECUTE FUNCTION fn_trg_verifica_lotacao();

-- ---------------------------------------------------------------------
-- 9. Procedimento armazenado: alta do paciente com geração do pagamento
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_dar_alta(p_id_internacao INTEGER,
                                        p_forma VARCHAR DEFAULT 'PIX')
LANGUAGE plpgsql AS $$
DECLARE
    v_total     NUMERIC(10,2);
    v_cobertura NUMERIC(5,2);
BEGIN
    UPDATE internacao SET data_alta = CURRENT_TIMESTAMP
     WHERE id_internacao = p_id_internacao AND data_alta IS NULL;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Internação % inexistente ou já encerrada.', p_id_internacao;
    END IF;

    v_total := fn_valor_internacao(p_id_internacao);

    SELECT COALESCE(c.percentual_cobertura, 0) INTO v_cobertura
      FROM internacao i
      JOIN paciente p      ON p.id_paciente = i.id_paciente
      LEFT JOIN convenio c ON c.id_convenio = p.id_convenio
     WHERE i.id_internacao = p_id_internacao;

    INSERT INTO pagamento (id_internacao, valor_total, valor_convenio, valor_paciente,
                           data_pagamento, forma_pagamento)
    VALUES (p_id_internacao, v_total,
            ROUND(v_total * v_cobertura / 100, 2),
            v_total - ROUND(v_total * v_cobertura / 100, 2),
            CURRENT_DATE,
            CASE WHEN v_cobertura = 100 THEN 'Convênio' ELSE p_forma END);
END;
$$;

-- ---------------------------------------------------------------------
-- 10. Visões (views)
-- ---------------------------------------------------------------------
-- Agenda completa das consultas com nomes de paciente, médico e especialidade
CREATE OR REPLACE VIEW vw_agenda_consultas AS
SELECT c.id_consulta,
       c.data_hora,
       c.status,
       c.tipo,
       p.nome  AS paciente,
       m.nome  AS medico,
       e.nome  AS especialidade,
       c.valor
  FROM consulta c
  JOIN paciente p      ON p.id_paciente = c.id_paciente
  JOIN medico m        ON m.id_medico = c.id_medico
  JOIN especialidade e ON e.id_especialidade = m.id_especialidade;

-- Situação atual de ocupação de cada quarto
CREATE OR REPLACE VIEW vw_ocupacao_quartos AS
SELECT q.numero,
       q.tipo,
       d.nome AS departamento,
       q.capacidade,
       COUNT(i.id_internacao)                 AS leitos_ocupados,
       q.capacidade - COUNT(i.id_internacao)  AS leitos_livres
  FROM quarto q
  JOIN departamento d    ON d.id_departamento = q.id_departamento
  LEFT JOIN internacao i ON i.id_quarto = q.id_quarto AND i.data_alta IS NULL
 GROUP BY q.id_quarto, q.numero, q.tipo, d.nome, q.capacidade;
