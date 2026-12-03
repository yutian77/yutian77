/*
 * mixcast_model.h
 * 钢水混浇差异评估模型 - 纯算法核心（不依赖数据库）
 *
 * 核心思想：
 *   1) 对每一种元素，用该元素在当前目标钢种中的允许公差半宽
 *      S_j = (上限 - 下限) / 2 作为尺度，把前后两炉的成分差
 *      无量纲化为 delta_j = |x_prev - x_next| / S_j；
 *      若没有钢种标准，则退化为配置的最小尺度或 5% 相对尺度。
 *   2) 用冶金危害权重 w_j 得到单元素影响 I_j = w_j * delta_j，
 *      取 I_j 最大者为"最严重/主导影响"。
 *   3) 综合差异指数 D = alpha * max(delta_j) + (1-alpha) * 加权平均(delta_j)，
 *      兼顾"最坏元素"和"整体水平"。
 *   4) 按 D 查分级规则得到混浇差异等级；任一元素 delta_j 超过其硬阈值
 *      时一票升级到 MC_ESCALATE_LEVEL。
 */
#ifndef MIXCAST_MODEL_H
#define MIXCAST_MODEL_H

#ifdef __cplusplus
extern "C" {
#endif

#define MC_MAX_ELEM        64
#define MC_MAX_RULE        16
#define MC_CD_LEN          16
#define MC_NAME_LEN        32
#define MC_ACTION_LEN      128

#define MC_DEFAULT_ALPHA   0.60   /* 最坏元素与平均水平的折中系数 */
#define MC_ESCALATE_LEVEL  4      /* 单元素硬阈值触发后的最低等级 */

/* 元素配置（来自 ELEM_WEIGHT 表） */
typedef struct {
    char   cd[MC_CD_LEN];        /* 元素代码，如 C/Mn/P/S */
    double weight;               /* 冶金危害权重 */
    double scale_min;            /* 最小归一化尺度（防止分母过小） */
    double hard_delta;           /* 单元素硬阈值，<=0 表示不启用 */
} McElemCfg;

/* 目标钢种成分标准（来自 GRADE_SPEC 表） */
typedef struct {
    char   cd[MC_CD_LEN];
    double lower;
    double upper;
    int    has;                  /* 1=有效标准 */
} McSpec;

/* 单元素评估结果 */
typedef struct {
    char   cd[MC_CD_LEN];
    double weight;
    double scale_min;
    double hard_delta;

    double val_prev;
    double val_next;
    int    has_prev;
    int    has_next;

    int    compared;             /* 1=两炉都有该元素，参与比较 */
    double scale;                /* 无量纲化尺度 S_j */
    double delta;                /* 无量纲差异 delta_j */
    double impact;               /* 单元素影响 I_j = w_j * delta_j */
    double contrib_pct;          /* 对总影响的贡献占比 % */
} McElemResult;

/* 综合评估结果 */
typedef struct {
    double d_index;              /* 综合差异指数 D */
    double d_mean;               /* 加权平均差异 */
    double d_max;                /* 最大单元素差异 */
    double alpha;
    int    elem_cnt;             /* 参与比较的元素数 */
    int    dominant_idx;         /* 影响最大元素下标，-1 表示无 */
    int    max_delta_idx;        /* 差异最大元素下标，-1 表示无 */
    int    escalate;             /* 1=触发单元素硬阈值升级 */
    int    level_no;             /* 分级结果，1..5 */
} McSummary;

/* 分级规则（来自 MIX_GRADE_RULE 表，按 D_LOWER 升序） */
typedef struct {
    int    level_no;
    char   name[MC_NAME_LEN];
    double d_lower;
    double d_upper;              /* <=0 表示无上限 */
    char   action[MC_ACTION_LEN];
} McGradeRule;

/* 计算无量纲化尺度 S_j */
double mc_derive_scale(double val_prev, double val_next,
                       double spec_lower, double spec_upper, int has_spec,
                       double cfg_scale_min);

/* 计算 delta/impact/贡献度/综合指数，items 需事先填好 val/weight/scale */
void mc_eval(McElemResult *items, int n, double alpha, McSummary *sum);

/* 按综合指数和硬阈值升级规则确定等级 */
int mc_grade(const McSummary *sum, const McGradeRule *rules, int rule_cnt);

const char *mc_level_default_name(int level);
const char *mc_level_default_action(int level);

#ifdef __cplusplus
}
#endif

#endif /* MIXCAST_MODEL_H */
