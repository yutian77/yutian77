/*
 * mixcast_model.c
 * 钢水混浇差异评估模型 - 纯算法实现
 */
#include "mixcast_model.h"

#include <math.h>
#include <string.h>

double mc_derive_scale(double val_prev, double val_next,
                       double spec_lower, double spec_upper, int has_spec,
                       double cfg_scale_min)
{
    double scale = 0.0;

    /* 优先使用目标钢种公差半宽：同为 1 个 delta 的元素差异具有可比性 */
    if (has_spec && spec_upper > spec_lower) {
        scale = (spec_upper - spec_lower) / 2.0;
    }

    /* 没有钢种标准时用配置的最小尺度兜底 */
    if (scale <= 0.0 && cfg_scale_min > 0.0) {
        scale = cfg_scale_min;
    }

    /* 仍无尺度时用 5% 相对尺度，避免痕量元素差异被放大 */
    if (scale <= 0.0) {
        double m = fabs(val_prev);
        if (fabs(val_next) > m) {
            m = fabs(val_next);
        }
        scale = (m > 1e-9) ? (m * 0.05) : 1e-6;
    }

    /* 最终再保证不低于配置下限 */
    if (cfg_scale_min > 0.0 && scale < cfg_scale_min) {
        scale = cfg_scale_min;
    }

    return scale;
}

void mc_eval(McElemResult *items, int n, double alpha, McSummary *sum)
{
    int i;
    int dom = -1;
    int maxd = -1;
    double sum_w = 0.0;
    double sum_wd = 0.0;
    double sum_impact = 0.0;
    double max_impact = -1.0;
    double max_delta = -1.0;

    memset(sum, 0, sizeof(*sum));
    sum->alpha = alpha;
    sum->dominant_idx = -1;
    sum->max_delta_idx = -1;

    for (i = 0; i < n; i++) {
        McElemResult *it = &items[i];

        it->delta = 0.0;
        it->impact = 0.0;
        it->contrib_pct = 0.0;

        if (!it->compared) {
            continue;
        }
        if (it->scale <= 0.0) {
            continue;
        }

        it->delta = fabs(it->val_prev - it->val_next) / it->scale;
        it->impact = it->weight * it->delta;

        sum_w += it->weight;
        sum_wd += it->weight * it->delta;
        sum_impact += it->impact;
        sum->elem_cnt++;

        if (it->delta > max_delta) {
            max_delta = it->delta;
            maxd = i;
        }
        if (it->impact > max_impact) {
            max_impact = it->impact;
            dom = i;
        }

        if (it->hard_delta > 0.0 && it->delta >= it->hard_delta) {
            sum->escalate = 1;
        }
    }

    sum->d_max = (maxd >= 0) ? items[maxd].delta : 0.0;
    sum->d_mean = (sum_w > 0.0) ? (sum_wd / sum_w) : 0.0;
    sum->d_index = alpha * sum->d_max + (1.0 - alpha) * sum->d_mean;
    sum->dominant_idx = dom;
    sum->max_delta_idx = maxd;

    if (sum_impact > 0.0) {
        for (i = 0; i < n; i++) {
            if (items[i].compared) {
                items[i].contrib_pct = items[i].impact / sum_impact * 100.0;
            }
        }
    }
}

int mc_grade(const McSummary *sum, const McGradeRule *rules, int rule_cnt)
{
    int i;
    int level = 0;

    /* rules 按 d_lower 升序，取第一个命中的区间 */
    for (i = 0; i < rule_cnt; i++) {
        const McGradeRule *r = &rules[i];
        if (sum->d_index >= r->d_lower &&
            (r->d_upper <= 0.0 || sum->d_index < r->d_upper)) {
            level = r->level_no;
            break;
        }
    }

    /* 超出最高档时归入最后一档 */
    if (level == 0 && rule_cnt > 0) {
        level = rules[rule_cnt - 1].level_no;
    }

    /* 单元素硬阈值：一票升级 */
    if (sum->escalate && level < MC_ESCALATE_LEVEL) {
        level = MC_ESCALATE_LEVEL;
    }

    if (level <= 0) {
        level = 1;
    }
    return level;
}

const char *mc_level_default_name(int level)
{
    switch (level) {
    case 1: return "轻微";
    case 2: return "一般";
    case 3: return "较严重";
    case 4: return "严重";
    case 5: return "禁止";
    default: return "未知";
    }
}

const char *mc_level_default_action(int level)
{
    switch (level) {
    case 1: return "正常混浇，过渡坯按常规处理";
    case 2: return "加强过渡，过渡坯降级或改判";
    case 3: return "切头切尾，按过渡坯判定";
    case 4: return "中间包隔离/换包，禁止连续混浇";
    case 5: return "禁止直接混浇，必须停浇处理";
    default: return "需人工确认";
    }
}
