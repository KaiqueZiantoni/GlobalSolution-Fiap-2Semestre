-- ============================================================================
-- TOMEI, DOUTOR - "Entre no clima da consulta"
-- Global Solution FIAP 2026/2 - CitizenTech
-- Disciplina: Building Relational Database
--
-- Integrantes (turma 1TDSPV):
--   RM 570294 - Kaique Ziantoni Guedes Rosa
--   RM 571506 - Silas Angare Pedroso de Oliveira
--
-- Banco: Oracle. Executar o arquivo inteiro de uma vez (F5 no SQL Developer)
-- em um esquema que ainda nao tenha estas tabelas.
--
-- Ordem do arquivo:
--   1. Criacao das tabelas e sequences
--   2. Carga de dados (INSERT)
--   3. Dez consultas numeradas
--   4. UPDATE
--   5. DELETE
--
-- Todos os dados de pessoas sao ficticios. Os textos estao sem acento de
-- proposito, para o arquivo abrir igual em qualquer codificacao.
-- ============================================================================

-- ============================================================================
-- 1. CRIACAO DAS TABELAS E SEQUENCES
--    Ordem das chaves estrangeiras: primeiro as tabelas sem FK, depois as
--    que dependem delas.
-- ============================================================================

-- ---------------------------------------------------------------- tb_paciente
CREATE TABLE tb_paciente (
    cd_paciente    NUMBER(8)      NOT NULL,
    nm_paciente    VARCHAR2(100)  NOT NULL,
    dt_nascimento  DATE           NOT NULL,
    nr_cep         VARCHAR2(8),
    nr_telefone    VARCHAR2(11),
    CONSTRAINT pk_tb_paciente PRIMARY KEY (cd_paciente)
);

COMMENT ON TABLE tb_paciente IS 'Pessoa idosa ou paciente cronico que usa o app para lembrar e registrar as doses.';
COMMENT ON COLUMN tb_paciente.cd_paciente IS 'Identificador do paciente (sq_tb_paciente).';
COMMENT ON COLUMN tb_paciente.nm_paciente IS 'Nome completo do paciente.';
COMMENT ON COLUMN tb_paciente.dt_nascimento IS 'Data de nascimento. A idade e calculada a partir dela.';
COMMENT ON COLUMN tb_paciente.nr_cep IS 'CEP da residencia, so digitos. Define a previsao do tempo usada nos alertas.';
COMMENT ON COLUMN tb_paciente.nr_telefone IS 'Telefone com DDD, so digitos.';

-- ---------------------------------------------------------------- tb_cuidador
CREATE TABLE tb_cuidador (
    cd_cuidador  NUMBER(8)      NOT NULL,
    nm_cuidador  VARCHAR2(100)  NOT NULL,
    nr_telefone  VARCHAR2(11)   NOT NULL,
    ds_email     VARCHAR2(120),
    CONSTRAINT pk_tb_cuidador PRIMARY KEY (cd_cuidador),
    CONSTRAINT uk_cuidador_email UNIQUE (ds_email)
);

COMMENT ON TABLE tb_cuidador IS 'Familiar ou profissional avisado quando uma dose do paciente fica sem registro.';
COMMENT ON COLUMN tb_cuidador.cd_cuidador IS 'Identificador do cuidador (sq_tb_cuidador).';
COMMENT ON COLUMN tb_cuidador.nm_cuidador IS 'Nome completo do cuidador.';
COMMENT ON COLUMN tb_cuidador.nr_telefone IS 'Telefone com DDD, so digitos. E por ele que o aviso chega.';
COMMENT ON COLUMN tb_cuidador.ds_email IS 'E-mail do cuidador. Nao se repete entre cuidadores.';

-- ------------------------------------------------------------- tb_medicamento
CREATE TABLE tb_medicamento (
    cd_medicamento      NUMBER(8)      NOT NULL,
    nm_medicamento      VARCHAR2(100)  NOT NULL,
    nm_principio_ativo  VARCHAR2(100)  NOT NULL,
    ds_classe           VARCHAR2(40),
    nr_ean              VARCHAR2(13),
    tp_forma            VARCHAR2(10)   NOT NULL,
    CONSTRAINT pk_tb_medicamento PRIMARY KEY (cd_medicamento),
    CONSTRAINT uk_medicamento_ean UNIQUE (nr_ean),
    CONSTRAINT ck_medicamento_forma CHECK (tp_forma IN ('COMPRIMIDO', 'GOTA', 'ML', 'UNIDADE'))
);

COMMENT ON TABLE tb_medicamento IS 'Catalogo de remedios que podem ser cadastrados na rotina de um paciente.';
COMMENT ON COLUMN tb_medicamento.cd_medicamento IS 'Identificador do medicamento (sq_tb_medicamento).';
COMMENT ON COLUMN tb_medicamento.nm_medicamento IS 'Nome como aparece para o paciente, com a concentracao.';
COMMENT ON COLUMN tb_medicamento.nm_principio_ativo IS 'Principio ativo do medicamento.';
COMMENT ON COLUMN tb_medicamento.ds_classe IS 'Classe do medicamento. E o que as regras de clima comparam.';
COMMENT ON COLUMN tb_medicamento.nr_ean IS 'Codigo de barras (EAN-13) lido da embalagem. Nao se repete.';
COMMENT ON COLUMN tb_medicamento.tp_forma IS 'Unidade em que a dose e contada: COMPRIMIDO, GOTA, ML ou UNIDADE.';

-- ------------------------------------------------------------- tb_regra_clima
CREATE TABLE tb_regra_clima (
    cd_regra               NUMBER(8)      NOT NULL,
    ds_classe_medicamento  VARCHAR2(40)   NOT NULL,
    ds_classe_combinada    VARCHAR2(40),
    tp_evento              VARCHAR2(7)    NOT NULL,
    vl_limiar              NUMBER(5,1)    NOT NULL,
    tp_nivel               VARCHAR2(7)    NOT NULL,
    ds_mensagem            VARCHAR2(160)  NOT NULL,
    ds_fonte               VARCHAR2(120)  NOT NULL,
    CONSTRAINT pk_tb_regra_clima PRIMARY KEY (cd_regra),
    CONSTRAINT ck_regra_evento CHECK (tp_evento IN ('CALOR', 'FRIO', 'AR_SECO', 'UV')),
    CONSTRAINT ck_regra_nivel CHECK (tp_nivel IN ('ATENCAO', 'CUIDADO', 'URGENTE'))
);

COMMENT ON TABLE tb_regra_clima IS 'Regra que cruza um evento de clima com uma classe de medicamento e define o alerta.';
COMMENT ON COLUMN tb_regra_clima.cd_regra IS 'Identificador da regra (sq_tb_regra_clima).';
COMMENT ON COLUMN tb_regra_clima.ds_classe_medicamento IS 'Classe de medicamento que dispara a regra.';
COMMENT ON COLUMN tb_regra_clima.ds_classe_combinada IS 'Segunda classe que precisa estar em uso junto. Nulo quando a regra olha uma classe so.';
COMMENT ON COLUMN tb_regra_clima.tp_evento IS 'Evento de clima: CALOR (maxima), FRIO (minima), AR_SECO (umidade minima) ou UV (indice).';
COMMENT ON COLUMN tb_regra_clima.vl_limiar IS 'Valor da previsao a partir do qual o alerta e emitido (graus C, % de umidade ou indice UV).';
COMMENT ON COLUMN tb_regra_clima.tp_nivel IS 'Nivel do alerta: ATENCAO, CUIDADO ou URGENTE.';
COMMENT ON COLUMN tb_regra_clima.ds_mensagem IS 'Mensagem curta, de conduta simples, mostrada ao paciente. Nunca fala de dose.';
COMMENT ON COLUMN tb_regra_clima.ds_fonte IS 'De onde veio a regra e o limiar.';

-- -------------------------------------------------------- tb_vinculo_cuidador
-- Tabela associativa do relacionamento N:N entre paciente e cuidador.
CREATE TABLE tb_vinculo_cuidador (
    cd_paciente    NUMBER(8)     NOT NULL,
    cd_cuidador    NUMBER(8)     NOT NULL,
    ds_parentesco  VARCHAR2(40)  NOT NULL,
    dt_vinculo     DATE          DEFAULT SYSDATE NOT NULL,
    st_ativo       CHAR(1)       DEFAULT 'S' NOT NULL,
    CONSTRAINT pk_tb_vinculo_cuidador PRIMARY KEY (cd_paciente, cd_cuidador),
    CONSTRAINT fk_vinculo_paciente FOREIGN KEY (cd_paciente) REFERENCES tb_paciente (cd_paciente),
    CONSTRAINT fk_vinculo_cuidador FOREIGN KEY (cd_cuidador) REFERENCES tb_cuidador (cd_cuidador),
    CONSTRAINT ck_vinculo_ativo CHECK (st_ativo IN ('S', 'N'))
);

COMMENT ON TABLE tb_vinculo_cuidador IS 'Associativa do N:N paciente x cuidador: quem acompanha quem, com qual parentesco.';
COMMENT ON COLUMN tb_vinculo_cuidador.cd_paciente IS 'Paciente acompanhado. Parte da chave primaria e FK de tb_paciente.';
COMMENT ON COLUMN tb_vinculo_cuidador.cd_cuidador IS 'Cuidador que acompanha. Parte da chave primaria e FK de tb_cuidador.';
COMMENT ON COLUMN tb_vinculo_cuidador.ds_parentesco IS 'Relacao do cuidador com o paciente (filha, neto, cuidadora profissional).';
COMMENT ON COLUMN tb_vinculo_cuidador.dt_vinculo IS 'Data em que o paciente autorizou o cuidador.';
COMMENT ON COLUMN tb_vinculo_cuidador.st_ativo IS 'S = o cuidador recebe avisos. N = autorizacao revogada.';

-- --------------------------------------------------------------- tb_posologia
CREATE TABLE tb_posologia (
    cd_posologia    NUMBER(8)     NOT NULL,
    cd_paciente     NUMBER(8)     NOT NULL,
    cd_medicamento  NUMBER(8)     NOT NULL,
    ds_periodo      VARCHAR2(6)   NOT NULL,
    qt_dose         NUMBER(5,2)   NOT NULL,
    tp_uso          VARCHAR2(10)  NOT NULL,
    tp_origem       VARCHAR2(9)   NOT NULL,
    dt_inicio       DATE          NOT NULL,
    dt_fim          DATE,
    st_ativo        CHAR(1)       DEFAULT 'S' NOT NULL,
    CONSTRAINT pk_tb_posologia PRIMARY KEY (cd_posologia),
    CONSTRAINT fk_posologia_paciente FOREIGN KEY (cd_paciente) REFERENCES tb_paciente (cd_paciente),
    CONSTRAINT fk_posologia_medicamento FOREIGN KEY (cd_medicamento) REFERENCES tb_medicamento (cd_medicamento),
    CONSTRAINT uk_posologia_horario UNIQUE (cd_paciente, cd_medicamento, ds_periodo, dt_inicio),
    CONSTRAINT ck_posologia_periodo CHECK (ds_periodo IN ('MANHA', 'ALMOCO', 'TARDE', 'NOITE')),
    CONSTRAINT ck_posologia_dose CHECK (qt_dose > 0),
    CONSTRAINT ck_posologia_uso CHECK (tp_uso IN ('CONTINUO', 'TEMPORARIO')),
    CONSTRAINT ck_posologia_origem CHECK (tp_origem IN ('RECEITADO', 'POR_CONTA')),
    CONSTRAINT ck_posologia_datas CHECK (dt_fim IS NULL OR dt_fim >= dt_inicio),
    CONSTRAINT ck_posologia_ativo CHECK (st_ativo IN ('S', 'N'))
);

COMMENT ON TABLE tb_posologia IS 'Remedio na rotina de um paciente. Uma linha por periodo do dia (manha, almoco, tarde, noite).';
COMMENT ON COLUMN tb_posologia.cd_posologia IS 'Identificador da posologia (sq_tb_posologia).';
COMMENT ON COLUMN tb_posologia.cd_paciente IS 'Paciente que toma o remedio. FK de tb_paciente.';
COMMENT ON COLUMN tb_posologia.cd_medicamento IS 'Remedio tomado. FK de tb_medicamento.';
COMMENT ON COLUMN tb_posologia.ds_periodo IS 'Periodo do dia da dose: MANHA, ALMOCO, TARDE ou NOITE.';
COMMENT ON COLUMN tb_posologia.qt_dose IS 'Quantidade por tomada, na unidade de tb_medicamento.tp_forma. Informada pelo paciente ou cuidador, nunca sugerida pelo sistema.';
COMMENT ON COLUMN tb_posologia.tp_uso IS 'CONTINUO ou TEMPORARIO.';
COMMENT ON COLUMN tb_posologia.tp_origem IS 'RECEITADO pelo medico ou comprado POR_CONTA.';
COMMENT ON COLUMN tb_posologia.dt_inicio IS 'Primeiro dia de uso.';
COMMENT ON COLUMN tb_posologia.dt_fim IS 'Ultimo dia de uso. Nulo no uso continuo sem data para acabar.';
COMMENT ON COLUMN tb_posologia.st_ativo IS 'S = gera lembrete. N = encerrada.';

-- ----------------------------------------------------------- tb_registro_dose
CREATE TABLE tb_registro_dose (
    cd_registro     NUMBER(10)    NOT NULL,
    cd_posologia    NUMBER(8)     NOT NULL,
    dt_prevista     DATE          NOT NULL,
    dt_confirmacao  DATE,
    tp_status       VARCHAR2(12)  DEFAULT 'SEM_REGISTRO' NOT NULL,
    tp_autor        VARCHAR2(8),
    CONSTRAINT pk_tb_registro_dose PRIMARY KEY (cd_registro),
    CONSTRAINT fk_registro_posologia FOREIGN KEY (cd_posologia) REFERENCES tb_posologia (cd_posologia),
    CONSTRAINT uk_registro_dose_prevista UNIQUE (cd_posologia, dt_prevista),
    CONSTRAINT ck_registro_status CHECK (tp_status IN ('REGISTRADO', 'SEM_REGISTRO', 'NAO_TOMOU')),
    CONSTRAINT ck_registro_autor CHECK (tp_autor IN ('PACIENTE', 'CUIDADOR')),
    CONSTRAINT ck_registro_coerencia CHECK (
        (tp_status = 'SEM_REGISTRO' AND tp_autor IS NULL AND dt_confirmacao IS NULL)
        OR
        (tp_status IN ('REGISTRADO', 'NAO_TOMOU') AND tp_autor IS NOT NULL AND dt_confirmacao IS NOT NULL)
    )
);

COMMENT ON TABLE tb_registro_dose IS 'Cada dose prevista e o que foi informado sobre ela: registrada, sem registro ou nao tomou.';
COMMENT ON COLUMN tb_registro_dose.cd_registro IS 'Identificador do registro (sq_tb_registro_dose).';
COMMENT ON COLUMN tb_registro_dose.cd_posologia IS 'Posologia que gerou a dose. FK de tb_posologia.';
COMMENT ON COLUMN tb_registro_dose.dt_prevista IS 'Dia e hora em que a dose estava prevista.';
COMMENT ON COLUMN tb_registro_dose.dt_confirmacao IS 'Dia e hora em que alguem informou a dose. Nulo enquanto esta sem registro.';
COMMENT ON COLUMN tb_registro_dose.tp_status IS 'REGISTRADO (botao Tomei), SEM_REGISTRO (ninguem informou) ou NAO_TOMOU (alguem informou que nao tomou).';
COMMENT ON COLUMN tb_registro_dose.tp_autor IS 'Quem informou: PACIENTE ou CUIDADOR. Nulo enquanto esta sem registro.';

-- ------------------------------------------------------------------ tb_alerta
CREATE TABLE tb_alerta (
    cd_alerta    NUMBER(10)   NOT NULL,
    cd_paciente  NUMBER(8)    NOT NULL,
    cd_regra     NUMBER(8)    NOT NULL,
    dt_emissao   DATE         DEFAULT SYSDATE NOT NULL,
    vl_previsto  NUMBER(5,1)  NOT NULL,
    st_lido      CHAR(1)      DEFAULT 'N' NOT NULL,
    CONSTRAINT pk_tb_alerta PRIMARY KEY (cd_alerta),
    CONSTRAINT fk_alerta_paciente FOREIGN KEY (cd_paciente) REFERENCES tb_paciente (cd_paciente),
    CONSTRAINT fk_alerta_regra FOREIGN KEY (cd_regra) REFERENCES tb_regra_clima (cd_regra),
    CONSTRAINT ck_alerta_lido CHECK (st_lido IN ('S', 'N'))
);

COMMENT ON TABLE tb_alerta IS 'Alerta de clima emitido para um paciente quando a previsao cruza o limiar de uma regra.';
COMMENT ON COLUMN tb_alerta.cd_alerta IS 'Identificador do alerta (sq_tb_alerta).';
COMMENT ON COLUMN tb_alerta.cd_paciente IS 'Paciente que recebeu o alerta. FK de tb_paciente.';
COMMENT ON COLUMN tb_alerta.cd_regra IS 'Regra que gerou o alerta. FK de tb_regra_clima.';
COMMENT ON COLUMN tb_alerta.dt_emissao IS 'Dia e hora em que o alerta foi emitido.';
COMMENT ON COLUMN tb_alerta.vl_previsto IS 'Valor da previsao que disparou o alerta, na unidade do evento da regra.';
COMMENT ON COLUMN tb_alerta.st_lido IS 'S = o paciente ja abriu o alerta. N = ainda nao.';

-- ------------------------------------------------------------------ sequences
-- Uma por tabela com chave simples (a associativa tem chave composta).
-- Comecam logo depois do ultimo codigo da carga abaixo, para a API cadastrar
-- sem conflito de chave.
CREATE SEQUENCE sq_tb_paciente START WITH 7 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_cuidador START WITH 7 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_medicamento START WITH 17 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_regra_clima START WITH 11 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_posologia START WITH 27 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_registro_dose START WITH 101 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE sq_tb_alerta START WITH 16 INCREMENT BY 1 NOCACHE NOCYCLE;

-- ============================================================================
-- 2. CARGA DE DADOS
--    187 registros no total, com dado em todas as tabelas.
-- ============================================================================

-- tb_paciente (6 registros)
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (1, 'Maria Aparecida Souza', DATE '1948-03-12', '01310100', '11900000101');
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (2, 'Jose Carlos Oliveira', DATE '1954-07-25', '03102000', '11900000102');
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (3, 'Antonia Ferreira Lima', DATE '1942-01-30', '04538132', '11900000103');
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (4, 'Benedito Santos', DATE '1959-05-08', '08010000', '11900000104');
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (5, 'Lourdes Pereira Costa', DATE '1967-09-14', '05407002', NULL);
INSERT INTO tb_paciente (cd_paciente, nm_paciente, dt_nascimento, nr_cep, nr_telefone) VALUES (6, 'Sebastiao Rodrigues', DATE '1945-02-19', '02011000', '11900000106');

-- tb_cuidador (6 registros)
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (1, 'Ana Souza', '11900000001', 'ana.souza@example.com');
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (2, 'Pedro Oliveira', '11900000002', 'pedro.oliveira@example.com');
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (3, 'Lucas Lima', '11900000003', 'lucas.lima@example.com');
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (4, 'Roberto Costa', '11900000004', 'roberto.costa@example.com');
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (5, 'Claudia Rodrigues', '11900000005', 'claudia.rodrigues@example.com');
INSERT INTO tb_cuidador (cd_cuidador, nm_cuidador, nr_telefone, ds_email) VALUES (6, 'Marta Regina Alves', '11900000006', 'marta.alves@example.com');

-- tb_medicamento (16 registros)
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (1, 'Losartana 50 mg', 'Losartana potassica', 'IECA_BRA', '2000000000015', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (2, 'Enalapril 10 mg', 'Maleato de enalapril', 'IECA_BRA', '2000000000022', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (3, 'Hidroclorotiazida 25 mg', 'Hidroclorotiazida', 'DIURETICO', '2000000000039', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (4, 'Anlodipino 5 mg', 'Besilato de anlodipino', 'ANTI_HIPERTENSIVO', '2000000000046', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (5, 'Furosemida 40 mg', 'Furosemida', 'DIURETICO', '2000000000053', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (6, 'Metformina 850 mg', 'Cloridrato de metformina', 'METFORMINA_SGLT2', '2000000000060', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (7, 'Empagliflozina 10 mg', 'Empagliflozina', 'METFORMINA_SGLT2', '2000000000077', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (8, 'Insulina NPH', 'Insulina humana NPH', 'INSULINA', '2000000000084', 'UNIDADE');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (9, 'Formoterol + budesonida (bombinha)', 'Fumarato de formoterol + budesonida', 'BRONCODILATADOR', '2000000000091', 'UNIDADE');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (10, 'Amitriptilina 25 mg', 'Cloridrato de amitriptilina', 'ANTICOLINERGICO', '2000000000107', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (11, 'Dexclorfeniramina 2 mg', 'Maleato de dexclorfeniramina', 'ANTI_HISTAMINICO_1G', '2000000000114', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (12, 'Doxiciclina 100 mg', 'Doxiciclina', 'FOTOSSENSIBILIZANTE', '2000000000121', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (13, 'Ibuprofeno 400 mg', 'Ibuprofeno', 'ANTI_INFLAMATORIO', '2000000000138', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (14, 'Sinvastatina 20 mg', 'Sinvastatina', 'HIPOLIPEMIANTE', '2000000000145', 'COMPRIMIDO');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (15, 'Omeprazol 20 mg', 'Omeprazol', 'INIBIDOR_BOMBA_PROTONS', '2000000000152', 'UNIDADE');
INSERT INTO tb_medicamento (cd_medicamento, nm_medicamento, nm_principio_ativo, ds_classe, nr_ean, tp_forma) VALUES (16, 'Levotiroxina 50 mcg', 'Levotiroxina sodica', 'HORMONIO_TIREOIDIANO', '2000000000169', 'COMPRIMIDO');

-- tb_regra_clima (10 registros)
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (1, 'DIURETICO', NULL, 'CALOR', 32, 'CUIDADO', 'Beba mais agua hoje. Evite o sol das 10 as 16.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (2, 'IECA_BRA', NULL, 'CALOR', 32, 'CUIDADO', 'Levante devagar. Beba agua.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (3, 'METFORMINA_SGLT2', NULL, 'CALOR', 35, 'URGENTE', 'Muito calor para quem toma seu remedio. Agua e sombra.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (4, 'ANTICOLINERGICO', NULL, 'CALOR', 33, 'URGENTE', 'Seu remedio dificulta suar. Fique em lugar fresco.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (5, 'ANTI_HISTAMINICO_1G', NULL, 'CALOR', 32, 'ATENCAO', 'Evite calor forte hoje.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (6, 'INSULINA', NULL, 'CALOR', 30, 'ATENCAO', 'Guarde a insulina longe do calor.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (7, 'ANTI_HIPERTENSIVO', NULL, 'FRIO', 12, 'ATENCAO', 'Frio pode subir a pressao. Meca esta semana.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (8, 'BRONCODILATADOR', NULL, 'AR_SECO', 30, 'ATENCAO', 'Ar seco. Beba agua e tenha a bombinha perto.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (9, 'FOTOSSENSIBILIZANTE', NULL, 'UV', 8, 'ATENCAO', 'Seu remedio deixa a pele sensivel. Protetor e sombra.', 'Rascunho do projeto, em validacao');
INSERT INTO tb_regra_clima (cd_regra, ds_classe_medicamento, ds_classe_combinada, tp_evento, vl_limiar, tp_nivel, ds_mensagem, ds_fonte) VALUES (10, 'ANTI_INFLAMATORIO', 'DIURETICO', 'CALOR', 32, 'CUIDADO', 'Essa combinacao pede cuidado no calor. Pergunte ao farmaceutico.', 'Rascunho do projeto, em validacao');

-- tb_vinculo_cuidador (8 registros)
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (1, 1, 'Filha', DATE '2026-06-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (2, 2, 'Filho', DATE '2026-06-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (3, 3, 'Neto', DATE '2026-06-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (5, 4, 'Marido', DATE '2026-06-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (6, 5, 'Filha', DATE '2026-06-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (3, 6, 'Cuidadora profissional', DATE '2026-08-10', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (6, 6, 'Cuidadora profissional', DATE '2026-09-01', 'S');
INSERT INTO tb_vinculo_cuidador (cd_paciente, cd_cuidador, ds_parentesco, dt_vinculo, st_ativo) VALUES (4, 6, 'Cuidadora profissional', DATE '2026-07-15', 'N');

-- tb_posologia (26 registros, uma linha por periodo do dia)
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (1, 1, 1, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (2, 1, 3, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (3, 1, 6, 'ALMOCO', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (4, 1, 6, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (5, 1, 13, 'ALMOCO', 1, 'TEMPORARIO', 'POR_CONTA', DATE '2026-11-08', DATE '2026-11-14', 'N');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (6, 1, 13, 'NOITE', 1, 'TEMPORARIO', 'POR_CONTA', DATE '2026-11-08', DATE '2026-11-14', 'N');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (7, 2, 2, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (8, 2, 2, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (9, 2, 14, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (10, 3, 8, 'MANHA', 10, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (11, 3, 8, 'NOITE', 10, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (12, 3, 4, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (13, 3, 5, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (14, 3, 10, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (15, 4, 9, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (16, 4, 9, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (17, 4, 11, 'NOITE', 1, 'TEMPORARIO', 'POR_CONTA', DATE '2026-11-12', DATE '2026-11-16', 'N');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (18, 5, 1, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (19, 5, 16, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (20, 5, 12, 'MANHA', 1, 'TEMPORARIO', 'RECEITADO', DATE '2026-11-05', DATE '2026-11-25', 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (21, 5, 12, 'NOITE', 1, 'TEMPORARIO', 'RECEITADO', DATE '2026-11-05', DATE '2026-11-25', 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (22, 6, 1, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (23, 6, 7, 'MANHA', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (24, 6, 6, 'ALMOCO', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (25, 6, 6, 'NOITE', 1, 'CONTINUO', 'RECEITADO', DATE '2026-06-01', NULL, 'S');
INSERT INTO tb_posologia (cd_posologia, cd_paciente, cd_medicamento, ds_periodo, qt_dose, tp_uso, tp_origem, dt_inicio, dt_fim, st_ativo) VALUES (26, 6, 15, 'MANHA', 1, 'CONTINUO', 'POR_CONTA', DATE '2026-03-01', NULL, 'S');

-- tb_registro_dose (100 registros, doses de 13/11/2026 a 16/11/2026)
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (1, 1, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:37', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (2, 2, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:05', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (3, 7, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (4, 10, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (5, 12, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:14', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (6, 13, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:42', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (7, 15, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (8, 18, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:20', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (9, 19, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (10, 20, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:30', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (11, 22, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (12, 23, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:57', 'YYYY-MM-DD HH24:MI'), 'NAO_TOMOU', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (13, 26, TO_DATE('2026-11-13 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 08:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (14, 3, TO_DATE('2026-11-13 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 12:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (15, 5, TO_DATE('2026-11-13 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 12:11', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (16, 24, TO_DATE('2026-11-13 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 12:00', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (17, 4, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:21', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (18, 6, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:16', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (19, 8, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:33', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (20, 9, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:26', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (21, 11, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:28', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (22, 14, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:33', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (23, 16, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:22', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (24, 17, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:16', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (25, 21, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:33', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (26, 25, TO_DATE('2026-11-13 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-13 20:02', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (27, 1, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:31', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (28, 2, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:18', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (29, 7, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:19', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (30, 10, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:28', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (31, 12, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:39', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (32, 13, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (33, 15, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:05', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (34, 18, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:14', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (35, 19, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (36, 20, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:16', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (37, 22, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:07', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (38, 23, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:17', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (39, 26, TO_DATE('2026-11-14 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 08:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (40, 3, TO_DATE('2026-11-14 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 12:11', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (41, 5, TO_DATE('2026-11-14 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 12:31', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (42, 24, TO_DATE('2026-11-14 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 12:10', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (43, 4, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:30', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (44, 6, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:03', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (45, 8, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:35', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (46, 9, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:39', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (47, 11, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:37', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (48, 14, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:13', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (49, 16, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:04', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (50, 17, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (51, 21, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:42', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (52, 25, TO_DATE('2026-11-14 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-14 20:36', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (53, 1, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:17', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (54, 2, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:05', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (55, 7, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:36', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (56, 10, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:17', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (57, 12, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (58, 13, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:26', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (59, 15, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:56', 'YYYY-MM-DD HH24:MI'), 'NAO_TOMOU', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (60, 18, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (61, 19, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:07', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (62, 20, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:32', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (63, 22, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:33', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (64, 23, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:40', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (65, 26, TO_DATE('2026-11-15 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 08:44', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (66, 3, TO_DATE('2026-11-15 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 13:54', 'YYYY-MM-DD HH24:MI'), 'NAO_TOMOU', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (67, 24, TO_DATE('2026-11-15 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 12:17', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (68, 4, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:05', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (69, 8, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:43', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (70, 9, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:11', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (71, 11, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:40', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (72, 14, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:10', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (73, 16, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 21:11', 'YYYY-MM-DD HH24:MI'), 'NAO_TOMOU', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (74, 17, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (75, 21, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-15 20:34', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (76, 25, TO_DATE('2026-11-15 20:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (77, 1, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:40', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (78, 2, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:10', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (79, 7, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (80, 10, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:30', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (81, 12, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:38', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (82, 13, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (83, 15, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:26', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (84, 18, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:37', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (85, 19, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:09', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (86, 20, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:21', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (87, 22, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (88, 23, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (89, 26, TO_DATE('2026-11-16 08:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 08:24', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (90, 3, TO_DATE('2026-11-16 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 12:26', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (91, 24, TO_DATE('2026-11-16 12:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 12:24', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (92, 4, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (93, 8, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:09', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (94, 9, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:32', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (95, 11, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:35', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'CUIDADOR');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (96, 14, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (97, 16, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), NULL, 'SEM_REGISTRO', NULL);
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (98, 17, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (99, 21, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:29', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');
INSERT INTO tb_registro_dose (cd_registro, cd_posologia, dt_prevista, dt_confirmacao, tp_status, tp_autor) VALUES (100, 25, TO_DATE('2026-11-16 20:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-11-16 20:02', 'YYYY-MM-DD HH24:MI'), 'REGISTRADO', 'PACIENTE');

-- tb_alerta (15 registros)
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (1, 1, 1, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (2, 1, 2, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (3, 2, 2, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (4, 3, 1, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (5, 3, 6, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (6, 5, 2, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (7, 6, 2, TO_DATE('2026-11-04 07:00', 'YYYY-MM-DD HH24:MI'), 32.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (8, 3, 6, TO_DATE('2026-11-07 07:00', 'YYYY-MM-DD HH24:MI'), 30.1, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (9, 5, 9, TO_DATE('2026-11-07 07:00', 'YYYY-MM-DD HH24:MI'), 9.5, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (10, 5, 9, TO_DATE('2026-11-10 07:00', 'YYYY-MM-DD HH24:MI'), 8.4, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (11, 5, 9, TO_DATE('2026-11-11 07:00', 'YYYY-MM-DD HH24:MI'), 8.9, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (12, 5, 9, TO_DATE('2026-11-13 07:00', 'YYYY-MM-DD HH24:MI'), 9.6, 'S');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (13, 5, 9, TO_DATE('2026-11-14 07:00', 'YYYY-MM-DD HH24:MI'), 9.6, 'N');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (14, 5, 9, TO_DATE('2026-11-15 07:00', 'YYYY-MM-DD HH24:MI'), 9.6, 'N');
INSERT INTO tb_alerta (cd_alerta, cd_paciente, cd_regra, dt_emissao, vl_previsto, st_lido) VALUES (15, 5, 9, TO_DATE('2026-11-16 07:00', 'YYYY-MM-DD HH24:MI'), 9.0, 'N');

COMMIT;

-- ============================================================================
-- 3. CONSULTAS
--    A carga de doses cobre o periodo de 13/11/2026 a 16/11/2026.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- CONSULTA 01
-- Pergunta: quais doses ficaram sem registro entre 13/11 e 16/11/2026, de qual
--           paciente e de qual remedio? (fila que o cuidador precisa conferir)
-- Recursos: INNER JOIN, WHERE, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.nm_paciente,
       m.nm_medicamento,
       po.ds_periodo,
       TO_CHAR(r.dt_prevista, 'DD/MM/YYYY HH24:MI') AS dt_dose_prevista
  FROM tb_registro_dose r
 INNER JOIN tb_posologia po ON po.cd_posologia = r.cd_posologia
 INNER JOIN tb_paciente p ON p.cd_paciente = po.cd_paciente
 INNER JOIN tb_medicamento m ON m.cd_medicamento = po.cd_medicamento
 WHERE r.tp_status = 'SEM_REGISTRO'
   AND r.dt_prevista >= DATE '2026-11-13'
   AND r.dt_prevista < DATE '2026-11-17'
 ORDER BY p.nm_paciente, r.dt_prevista, m.nm_medicamento;

-- ----------------------------------------------------------------------------
-- CONSULTA 02
-- Pergunta: qual a taxa de adesao (%) de cada paciente, isto e, quantas das
--           doses previstas foram registradas?
-- Recursos: COUNT, SUM, calculo no SELECT, GROUP BY, INNER JOIN, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.cd_paciente,
       p.nm_paciente,
       COUNT(r.cd_registro) AS qt_doses_previstas,
       SUM(CASE WHEN r.tp_status = 'REGISTRADO' THEN 1 ELSE 0 END) AS qt_doses_registradas,
       ROUND(SUM(CASE WHEN r.tp_status = 'REGISTRADO' THEN 1 ELSE 0 END) * 100 / COUNT(r.cd_registro), 1) AS vl_taxa_adesao
  FROM tb_paciente p
 INNER JOIN tb_posologia po ON po.cd_paciente = p.cd_paciente
 INNER JOIN tb_registro_dose r ON r.cd_posologia = po.cd_posologia
 GROUP BY p.cd_paciente, p.nm_paciente
 ORDER BY vl_taxa_adesao, p.nm_paciente;

-- ----------------------------------------------------------------------------
-- CONSULTA 03
-- Pergunta: quais pacientes tem mais de 3 doses sem registro e merecem um
--           contato do cuidador?
-- Recursos: COUNT, GROUP BY, HAVING, INNER JOIN, WHERE, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.cd_paciente,
       p.nm_paciente,
       COUNT(r.cd_registro) AS qt_sem_registro
  FROM tb_paciente p
 INNER JOIN tb_posologia po ON po.cd_paciente = p.cd_paciente
 INNER JOIN tb_registro_dose r ON r.cd_posologia = po.cd_posologia
 WHERE r.tp_status = 'SEM_REGISTRO'
 GROUP BY p.cd_paciente, p.nm_paciente
HAVING COUNT(r.cd_registro) > 3
 ORDER BY qt_sem_registro DESC, p.nm_paciente;

-- ----------------------------------------------------------------------------
-- CONSULTA 04
-- Pergunta: quais pacientes usam remedio comprado por conta propria, quantos
--           remedios sao e quantas tomadas por dia isso representa? (item que
--           o relatorio destaca para o medico)
-- Recursos: COUNT, SUM, GROUP BY, INNER JOIN, WHERE, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.nm_paciente,
       COUNT(DISTINCT po.cd_medicamento) AS qt_remedios_por_conta,
       COUNT(po.cd_posologia) AS qt_tomadas_por_dia,
       SUM(po.qt_dose) AS qt_unidades_por_dia
  FROM tb_paciente p
 INNER JOIN tb_posologia po ON po.cd_paciente = p.cd_paciente
 WHERE po.tp_origem = 'POR_CONTA'
 GROUP BY p.nm_paciente
 ORDER BY qt_tomadas_por_dia DESC, p.nm_paciente;

-- ----------------------------------------------------------------------------
-- CONSULTA 05
-- Pergunta: quais pacientes estao sem nenhum cuidador ativo vinculado e qual a
--           idade de cada um? (quem fica sem aviso quando a dose nao e
--           registrada)
-- Recursos: LEFT JOIN, calculo no SELECT, WHERE, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.cd_paciente,
       p.nm_paciente,
       TRUNC(MONTHS_BETWEEN(SYSDATE, p.dt_nascimento) / 12) AS nr_idade
  FROM tb_paciente p
  LEFT JOIN tb_vinculo_cuidador v ON v.cd_paciente = p.cd_paciente
                                 AND v.st_ativo = 'S'
 WHERE v.cd_cuidador IS NULL
 ORDER BY nr_idade DESC, p.nm_paciente;

-- ----------------------------------------------------------------------------
-- CONSULTA 06
-- Pergunta: quais regras de clima nunca geraram alerta? (regras para revisar
--           o limiar antes da validacao)
-- Recursos: RIGHT JOIN, WHERE, ORDER BY
-- ----------------------------------------------------------------------------
SELECT rc.cd_regra,
       rc.tp_evento,
       rc.ds_classe_medicamento,
       rc.vl_limiar,
       rc.tp_nivel
  FROM tb_alerta a
 RIGHT JOIN tb_regra_clima rc ON rc.cd_regra = a.cd_regra
 WHERE a.cd_alerta IS NULL
 ORDER BY rc.tp_evento, rc.cd_regra;

-- ----------------------------------------------------------------------------
-- CONSULTA 07
-- Pergunta: quais pacientes tomam mais remedios ativos do que a media dos
--           pacientes? (rotina mais dificil de seguir)
-- Recursos: subconsulta, COUNT, AVG, GROUP BY, HAVING, INNER JOIN, ORDER BY
-- ----------------------------------------------------------------------------
SELECT p.cd_paciente,
       p.nm_paciente,
       COUNT(DISTINCT po.cd_medicamento) AS qt_remedios_ativos
  FROM tb_paciente p
 INNER JOIN tb_posologia po ON po.cd_paciente = p.cd_paciente
 WHERE po.st_ativo = 'S'
 GROUP BY p.cd_paciente, p.nm_paciente
HAVING COUNT(DISTINCT po.cd_medicamento) > (SELECT AVG(t.qt_remedios)
                                              FROM (SELECT COUNT(DISTINCT po2.cd_medicamento) AS qt_remedios
                                                      FROM tb_posologia po2
                                                     WHERE po2.st_ativo = 'S'
                                                     GROUP BY po2.cd_paciente) t)
 ORDER BY qt_remedios_ativos DESC, p.nm_paciente;

-- ----------------------------------------------------------------------------
-- CONSULTA 08
-- Pergunta: por evento de clima e nivel, quantos alertas foram emitidos e qual
--           o valor previsto medio, maximo e minimo que os disparou?
-- Recursos: COUNT, AVG, MAX, MIN, GROUP BY, INNER JOIN, ORDER BY
-- ----------------------------------------------------------------------------
SELECT rc.tp_evento,
       rc.tp_nivel,
       COUNT(a.cd_alerta) AS qt_alertas,
       ROUND(AVG(a.vl_previsto), 1) AS vl_previsto_medio,
       MAX(a.vl_previsto) AS vl_previsto_maximo,
       MIN(a.vl_previsto) AS vl_previsto_minimo
  FROM tb_alerta a
 INNER JOIN tb_regra_clima rc ON rc.cd_regra = a.cd_regra
 GROUP BY rc.tp_evento, rc.tp_nivel
 ORDER BY rc.tp_evento, rc.tp_nivel;

-- ----------------------------------------------------------------------------
-- CONSULTA 09
-- Pergunta: o que fugiu do normal nas doses da paciente Maria Aparecida Souza
--           (codigo 1), em ordem de data? Sao as linhas de excecao do
--           relatorio para o medico: dose sem registro, dose informada como
--           nao tomada e dose confirmada pelo cuidador.
-- Recursos: INNER JOIN, WHERE com AND/OR, calculo no SELECT, ORDER BY
-- ----------------------------------------------------------------------------
SELECT TO_CHAR(r.dt_prevista, 'DD/MM/YYYY HH24:MI') AS dt_dose_prevista,
       m.nm_medicamento,
       po.ds_periodo,
       r.tp_status,
       r.tp_autor,
       ROUND((r.dt_confirmacao - r.dt_prevista) * 24 * 60) AS qt_minutos_ate_informar
  FROM tb_registro_dose r
 INNER JOIN tb_posologia po ON po.cd_posologia = r.cd_posologia
 INNER JOIN tb_medicamento m ON m.cd_medicamento = po.cd_medicamento
 WHERE po.cd_paciente = 1
   AND (r.tp_status <> 'REGISTRADO' OR r.tp_autor = 'CUIDADOR')
 ORDER BY r.dt_prevista, m.nm_medicamento;

-- ----------------------------------------------------------------------------
-- CONSULTA 10
-- Pergunta: quantos pacientes cada cuidador acompanha e quantas doses desses
--           pacientes estao sem registro? (carga de cada cuidador)
-- Recursos: LEFT JOIN, COUNT, GROUP BY, ORDER BY
-- ----------------------------------------------------------------------------
SELECT c.cd_cuidador,
       c.nm_cuidador,
       COUNT(DISTINCT v.cd_paciente) AS qt_pacientes,
       COUNT(r.cd_registro) AS qt_doses_sem_registro
  FROM tb_cuidador c
  LEFT JOIN tb_vinculo_cuidador v ON v.cd_cuidador = c.cd_cuidador
                                 AND v.st_ativo = 'S'
  LEFT JOIN tb_posologia po ON po.cd_paciente = v.cd_paciente
  LEFT JOIN tb_registro_dose r ON r.cd_posologia = po.cd_posologia
                              AND r.tp_status = 'SEM_REGISTRO'
 GROUP BY c.cd_cuidador, c.nm_cuidador
 ORDER BY qt_doses_sem_registro DESC, c.nm_cuidador;

-- ============================================================================
-- 4. UPDATE
--    A cuidadora Ana Souza confirma, as 21:10, a dose de Metformina 850 mg da
--    paciente Maria Aparecida Souza que estava sem registro em 16/11/2026 as
--    20:00. O registro passa de SEM_REGISTRO para REGISTRADO.
-- ============================================================================
UPDATE tb_registro_dose
   SET tp_status = 'REGISTRADO',
       dt_confirmacao = TO_DATE('2026-11-16 21:10', 'YYYY-MM-DD HH24:MI'),
       tp_autor = 'CUIDADOR'
 WHERE cd_registro = 92
   AND tp_status = 'SEM_REGISTRO';

COMMIT;

-- ============================================================================
-- 5. DELETE
--    O paciente Benedito Santos (codigo 4) pediu para apagar de vez o vinculo
--    ja revogado com a cuidadora Marta Regina Alves (codigo 6).
-- ============================================================================
DELETE FROM tb_vinculo_cuidador
 WHERE cd_paciente = 4
   AND cd_cuidador = 6
   AND st_ativo = 'N';

COMMIT;
