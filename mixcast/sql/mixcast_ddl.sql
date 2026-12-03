-- =====================================================================
-- 钢水混浇差异评估 - DB2 建表与示例数据
-- 说明：脚本按 UTF-8 编写，执行前请确认数据库代码页支持中文注释数据。
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. 炉次主表
-- ---------------------------------------------------------------------
CREATE TABLE HEAT_MASTER (
    HEAT_NO      VARCHAR(32)  NOT NULL,
    GRADE_CD     VARCHAR(32)  NOT NULL,
    LADLE_NO     VARCHAR(32),
    HEAT_TIME    TIMESTAMP,
    PRIMARY KEY (HEAT_NO)
);

-- ---------------------------------------------------------------------
-- 2. 炉次实际成分
-- ---------------------------------------------------------------------
CREATE TABLE HEAT_COMPOSITION (
    HEAT_NO      VARCHAR(32)  NOT NULL,
    ELEMENT_CD   VARCHAR(16)  NOT NULL,
    ELEM_VAL     DECIMAL(12,6),
    SAMPLE_TIME  TIMESTAMP,
    PRIMARY KEY (HEAT_NO, ELEMENT_CD)
);

-- ---------------------------------------------------------------------
-- 3. 目标钢种成分标准（上下限）
-- ---------------------------------------------------------------------
CREATE TABLE GRADE_SPEC (
    GRADE_CD     VARCHAR(32)  NOT NULL,
    ELEMENT_CD   VARCHAR(16)  NOT NULL,
    LOWER_LIM    DECIMAL(12,6),
    UPPER_LIM    DECIMAL(12,6),
    TARGET_VAL   DECIMAL(12,6),
    PRIMARY KEY (GRADE_CD, ELEMENT_CD)
);

-- ---------------------------------------------------------------------
-- 4. 元素权重与阈值配置
--    WEIGHT      : 冶金危害权重（越大越敏感）
--    SCALE_MIN   : 归一化尺度下限，防止分母过小
--    HARD_DELTA  : 单元素无量纲差异硬阈值，超过则等级一票升级
-- ---------------------------------------------------------------------
CREATE TABLE ELEM_WEIGHT (
    ELEMENT_CD   VARCHAR(16)  NOT NULL,
    ELEM_NAME    VARCHAR(32),
    WEIGHT       DECIMAL(8,4) NOT NULL,
    SCALE_MIN    DECIMAL(12,6),
    HARD_DELTA   DECIMAL(8,2),
    PRIMARY KEY (ELEMENT_CD)
);

-- ---------------------------------------------------------------------
-- 5. 混浇差异分级规则
--    D_UPPER <= 0 表示无上限（最高档）
-- ---------------------------------------------------------------------
CREATE TABLE MIX_GRADE_RULE (
    LEVEL_NO     SMALLINT     NOT NULL,
    LEVEL_NAME   VARCHAR(32)  NOT NULL,
    D_LOWER      DECIMAL(10,4) NOT NULL,
    D_UPPER      DECIMAL(10,4),
    ACTION_DESC  VARCHAR(128),
    COLOR_CD     VARCHAR(8),
    PRIMARY KEY (LEVEL_NO)
);

-- ---------------------------------------------------------------------
-- 6. 评估结果主表 / 明细表
-- ---------------------------------------------------------------------
CREATE TABLE MIX_EVAL_RESULT (
    EVAL_ID        VARCHAR(48)  NOT NULL,
    PREV_HEAT_NO   VARCHAR(32),
    NEXT_HEAT_NO   VARCHAR(32),
    TUNDISH_NO     VARCHAR(32),
    TARGET_GRADE   VARCHAR(32),
    D_INDEX        DECIMAL(12,6),
    D_MEAN         DECIMAL(12,6),
    D_MAX          DECIMAL(12,6),
    DOMINANT_ELEM  VARCHAR(16),
    MAX_DELTA_ELEM VARCHAR(16),
    LEVEL_NO       SMALLINT,
    LEVEL_NAME     VARCHAR(32),
    ACTION_DESC    VARCHAR(128),
    ELEM_CNT       SMALLINT,
    EVAL_TIME      TIMESTAMP,
    PRIMARY KEY (EVAL_ID)
);

CREATE TABLE MIX_EVAL_DETAIL (
    EVAL_ID      VARCHAR(48)  NOT NULL,
    ELEMENT_CD   VARCHAR(16)  NOT NULL,
    VAL_PREV     DECIMAL(12,6),
    VAL_NEXT     DECIMAL(12,6),
    SCALE_VAL    DECIMAL(12,6),
    DELTA_DIM    DECIMAL(12,6),
    WEIGHT_VAL   DECIMAL(8,4),
    IMPACT_VAL   DECIMAL(12,6),
    CONTRIB_PCT  DECIMAL(8,2),
    COMPARE_FLAG VARCHAR(12),
    PRIMARY KEY (EVAL_ID, ELEMENT_CD)
);

-- =====================================================================
-- 示例配置
-- =====================================================================

INSERT INTO ELEM_WEIGHT (ELEMENT_CD, ELEM_NAME, WEIGHT, SCALE_MIN, HARD_DELTA) VALUES
 ('C',  '碳',   1.0, 0.0100, 3.0),
 ('Si', '硅',   0.8, 0.0500, 3.0),
 ('Mn', '锰',   1.0, 0.0500, 3.0),
 ('P',  '磷',   1.2, 0.0050, 2.5),
 ('S',  '硫',   1.3, 0.0050, 2.5),
 ('Al', '铝',   1.0, 0.0050, 3.0),
 ('Cr', '铬',   0.7, 0.0300, 3.0),
 ('Ni', '镍',   0.7, 0.0300, 3.0),
 ('Cu', '铜',   0.8, 0.0300, 3.0),
 ('N',  '氮',   1.1, 0.0020, 2.5),
 ('O',  '氧',   1.2, 0.0010, 2.5),
 ('H',  '氢',   1.5, 0.0002, 2.0),
 ('Ti', '钛',   0.8, 0.0050, 3.0),
 ('Nb', '铌',   0.8, 0.0050, 3.0),
 ('V',  '钒',   0.6, 0.0050, 3.0),
 ('B',  '硼',   1.2, 0.0002, 2.0),
 ('Ca', '钙',   0.6, 0.0020, 3.0);

INSERT INTO MIX_GRADE_RULE (LEVEL_NO, LEVEL_NAME, D_LOWER, D_UPPER, ACTION_DESC, COLOR_CD) VALUES
 (1, '轻微',   0.0000, 0.5000, '正常混浇，过渡坯按常规处理',           'G'),
 (2, '一般',   0.5000, 1.0000, '加强过渡，过渡坯降级或改判',           'Y'),
 (3, '较严重', 1.0000, 2.0000, '切头切尾，按过渡坯判定',               'O'),
 (4, '严重',   2.0000, 3.5000, '中间包隔离/换包，禁止连续混浇',        'R'),
 (5, '禁止',   3.5000, NULL,   '禁止直接混浇，必须停浇处理',           'B');

-- 目标钢种 Q345B 成分标准（示例）
INSERT INTO GRADE_SPEC (GRADE_CD, ELEMENT_CD, LOWER_LIM, UPPER_LIM, TARGET_VAL) VALUES
 ('Q345B', 'C',  0.140, 0.200, 0.170),
 ('Q345B', 'Si', 0.200, 0.500, 0.300),
 ('Q345B', 'Mn', 1.200, 1.600, 1.400),
 ('Q345B', 'P',  0.000, 0.030, 0.015),
 ('Q345B', 'S',  0.000, 0.030, 0.015),
 ('Q345B', 'Al', 0.015, 0.045, 0.030),
 ('Q345B', 'Cr', 0.000, 0.300, 0.150),
 ('Q345B', 'Ni', 0.000, 0.300, 0.150),
-- Cu 为残留元素：目标值 0、只有上限，LOWER_LIM 允许为 NULL
 ('Q345B', 'Cu', NULL,  0.300, 0.000),
 ('Q345B', 'N',  0.000, 0.012, 0.006);

-- 前炉 Q235B（低碳低锰）
INSERT INTO HEAT_MASTER (HEAT_NO, GRADE_CD, LADLE_NO, HEAT_TIME) VALUES
 ('H2024120101', 'Q235B', 'L-001', CURRENT TIMESTAMP),
 ('H2024120102', 'Q345B', 'L-002', CURRENT TIMESTAMP);

INSERT INTO HEAT_COMPOSITION (HEAT_NO, ELEMENT_CD, ELEM_VAL, SAMPLE_TIME) VALUES
 ('H2024120101', 'C',  0.160, CURRENT TIMESTAMP),
 ('H2024120101', 'Si', 0.220, CURRENT TIMESTAMP),
 ('H2024120101', 'Mn', 0.550, CURRENT TIMESTAMP),
 ('H2024120101', 'P',  0.020, CURRENT TIMESTAMP),
 ('H2024120101', 'S',  0.015, CURRENT TIMESTAMP),
 ('H2024120101', 'Al', 0.030, CURRENT TIMESTAMP),
 ('H2024120101', 'Cr', 0.100, CURRENT TIMESTAMP),
 ('H2024120101', 'Ni', 0.080, CURRENT TIMESTAMP),
 ('H2024120101', 'Cu', 0.090, CURRENT TIMESTAMP),
 ('H2024120101', 'N',  0.006, CURRENT TIMESTAMP);

INSERT INTO HEAT_COMPOSITION (HEAT_NO, ELEMENT_CD, ELEM_VAL, SAMPLE_TIME) VALUES
 ('H2024120102', 'C',  0.170, CURRENT TIMESTAMP),
 ('H2024120102', 'Si', 0.280, CURRENT TIMESTAMP),
 ('H2024120102', 'Mn', 1.350, CURRENT TIMESTAMP),
 ('H2024120102', 'P',  0.022, CURRENT TIMESTAMP),
 ('H2024120102', 'S',  0.018, CURRENT TIMESTAMP),
 ('H2024120102', 'Al', 0.025, CURRENT TIMESTAMP),
 ('H2024120102', 'Cr', 0.120, CURRENT TIMESTAMP),
 ('H2024120102', 'Ni', 0.090, CURRENT TIMESTAMP),
 ('H2024120102', 'Cu', 0.100, CURRENT TIMESTAMP),
 ('H2024120102', 'N',  0.007, CURRENT TIMESTAMP);

COMMIT;
