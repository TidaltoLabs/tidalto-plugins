{
  "preset": "tech-spec",
  "theme": "navy-gold",
  "meta": {
    "kicker": "技术架构评审与评测设计报告（通用样板）",
    "title": "统一检索服务与质量评测体系架构评审报告",
    "subtitle": "分层链路设计 · 离线基准评测 · 稳定性与容量治理 · 上线准入门禁",
    "doc_code": "ARCH-2027-V1.0",
    "org": "基础平台与质量工程组",
    "date": "2027 年 1 月",
    "status": "评审定稿",
    "scope": "覆盖多路召回引擎、重排融合层、离线评测集构建与线上灰度观测链路（通用示例，不含特定业务数据）",
    "closing_note": "本报告 Markdown、双轨或无分页离线 HTML、A4 PDF 与移动端长图均由单一数据真源同源编译生成，经 6 项自动化 DOM/SVG 排版门禁与内容门禁双重校验。"
  },
  "sections": [
    {
      "id": "sec-overview",
      "nav_title": "一、评审摘要与目标",
      "title": "一、评审摘要、基线指标与核心判定规则",
      "blocks": [
        {
          "type": "lead_box",
          "label": "评审结论",
          "text": "当前检索服务已完成多路召回与重排流水线的初版解耦，建议按「先固化离线基准、再灰度放量重排策略」两步推进。以下指标均为示例占位基线，立项前请替换为实测结果。"
        },
        {
          "type": "kpi_strip",
          "items": [
            { "label": "离线集规模", "value": "1,200 题", "note": "覆盖精确匹配 / 语义改写 / 长尾三类" },
            { "label": "召回命中率 @10", "value": "91.4%", "note": "基线 86.2%（+5.2pp 示例）" },
            { "label": "端到端 P95 时延", "value": "148 ms", "note": "门禁预算 ≤ 180 ms" },
            { "label": "自动门禁覆盖", "value": "100%", "note": "回归全绿方可触发灰度发布" }
          ]
        },
        {
          "type": "formula_box",
          "label": "综合质量评分与准入规则",
          "formula": "Score_total = 0.45 * Recall@10 + 0.35 * NDCG@10 + 0.20 * Faithfulness_rate   (门禁: P95 <= 180ms)",
          "note": "仅当综合评分较现网基线提升 >= 0.015 且分项退化幅度 <= 0.005 时，候选策略方具备进入灰度流量池的资格。"
        },
        {
          "type": "callout",
          "tone": "info",
          "title": "数据口径说明",
          "text": "本模板所有数值、接口名与阈值仅作通用示例；实际落地时须同步标注采样时间窗口、样本量与异常剔除规则。"
        }
      ]
    },
    {
      "id": "sec-pipeline",
      "nav_title": "二、架构与处理链路",
      "kicker": "第二节 · 架构设计",
      "tag": "链路与门禁",
      "title": "二、检索融合架构与关键模块对比",
      "blocks": [
        {
          "type": "svg",
          "kind": "pipeline",
          "title": "多路召回与重排融合流水线（示例架构）",
          "stages": [
            { "label": "阶段 1 · 解析", "title": "查询归一化与意图路由", "detail": "词法清洗 · 实体识别" },
            { "label": "阶段 2 · 召回", "title": "稀疏与稠密双路召回", "detail": "倒排索引 + 向量近邻" },
            { "label": "阶段 3 · 融合", "title": "加权归并与去重过滤", "detail": "权限裁剪 · 时效衰减" },
            { "label": "阶段 4 · 重排", "title": "交叉精排与置信截断", "detail": "低置信自动触发兜底" }
          ],
          "gate_bar": "全链路观测：统一 trace_id 透传 · 离线基准自动回归 · 异常熔断降级至倒排基线"
        },
        {
          "type": "cards_2col",
          "cards": [
            {
              "title": "设计原则与收益",
              "tone": "default",
              "items": [
                "将查询解析、召回、融合、精排彻底拆分为独立无状态阶段，便于单点压测与回滚。",
                "对 `timeout_budget` 实行逐层递减分配，防止尾部精排长尾拖垮整体 SLA。"
              ]
            },
            {
              "title": "明确边界与非目标",
              "tone": "teal",
              "items": [
                "本期不改动底层离线索引构建周期，仅复用既有增量同步管道。",
                "未通过安全审计与权限过滤验证的数据源严禁接入统一召回入口。"
              ]
            }
          ]
        },
        {
          "type": "table",
          "title": "关键契约字段与上线门禁矩阵",
          "compact": true,
          "headers": ["模块键 `module_key`", "核心阈值 `sla_limit`", "当前状态", "评审结论", "优先级"],
          "col_widths": ["24%", "24%", "17%", "19%", "16%"],
          "aligns": ["l", "c", "c", "c", "c"],
          "rows": [
            [
              { "text": "`query_normalizer` 查询归一", "bold": true },
              "`P95 <= 12ms`",
              { "pill": "已通过", "kind": "st", "tone": "ok" },
              { "pill": "准予上线", "kind": "dec", "tone": "ok" },
              { "pill": "P0 必选", "kind": "prio", "tone": "warn" }
            ],
            [
              { "text": "`hybrid_retriever` 双路召回", "bold": true },
              "`P95 <= 68ms`",
              { "pill": "已通过", "kind": "st", "tone": "ok" },
              { "pill": "准予上线", "kind": "dec", "tone": "ok" },
              { "pill": "P0 必选", "kind": "prio", "tone": "warn" }
            ],
            [
              { "text": "`cross_reranker` 交叉精排", "bold": true },
              "`P95 <= 85ms`",
              { "pill": "灰度观察", "kind": "st", "tone": "warn" },
              { "pill": "限流放量", "kind": "dec", "tone": "info" },
              { "pill": "P1 观察", "kind": "prio", "tone": "info" }
            ],
            [
              { "text": "`fallback_guard` 降级熔断", "bold": true },
              "`错误率 < 0.2%`",
              { "pill": "待复测", "kind": "st", "tone": "neutral" },
              { "pill": "暂缓合入", "kind": "dec", "tone": "warn" },
              { "pill": "P1 阻塞", "kind": "prio", "tone": "warn" }
            ]
          ]
        }
      ]
    },
    {
      "id": "sec-eval",
      "nav_title": "三、评测与决策对比",
      "kicker": "第三节 · 量化对比",
      "tag": "离线回归与归因",
      "title": "三、候选策略离线对比与风险归因",
      "blocks": [
        {
          "type": "svg",
          "kind": "compare",
          "caption": "图 2：不同召回/重排策略在离线基准集上的质量与时延对比（示例数据）",
          "panels": [
            {
              "title": "① 综合质量评分（满分 100，越高越优）",
              "items": [
                { "label": "纯倒排基线", "value": 74.2, "display": "74.2 分" },
                { "label": "双路召回融合", "value": 86.5, "display": "86.5 分" },
                { "label": "双路召回+精排", "value": 91.4, "display": "91.4 分", "highlight": true }
              ]
            },
            {
              "title": "② 端到端 P95 时延（ms，门禁 ≤ 180ms）",
              "items": [
                { "label": "纯倒排基线", "value": 42, "display": "42 ms" },
                { "label": "双路召回融合", "value": 96, "display": "96 ms" },
                { "label": "双路召回+精排", "value": 148, "display": "148 ms", "highlight": true }
              ]
            }
          ]
        },
        {
          "type": "cards_3col",
          "cards": [
            {
              "title": "收益归因",
              "tone": "teal",
              "body": "语义改写与跨术语查询的召回提升贡献了主要增量，精排层显著压低了前 3 位噪声文档排序。"
            },
            {
              "title": "已知退化",
              "tone": "gold",
              "body": "极短编号或精确代码片段在纯向量召回下易受近邻扰动，需通过词法精确通道加权兜底。"
            },
            {
              "title": "回滚策略",
              "tone": "default",
              "body": "当连续 5 分钟错误率超阈值或 P95 越过 200ms，自动切回双路融合基线并保留失败追踪样本。"
            }
          ]
        },
        {
          "type": "list",
          "title": "上线前必查验收动作",
          "items": [
            "完成 1,200 题离线基准全量回归并归档差异明细，无核心分项超阈值退化。",
            "验证 `fallback_guard` 故障注入演练：精排节点超时后 1 秒内无感降级。",
            "核对离线 HTML 与 A4 PDF 导出结果，确保双端关键数字与结论 100% 一致。"
          ]
        },
        {
          "type": "callout",
          "tone": "warn",
          "title": "安全与脱敏红线提醒",
          "text": "评审报告、图表与示例载荷中严禁留存任何真实口令、密钥、内网实机地址或未脱敏业务隐私数据。"
        }
      ]
    }
  ],
  "checks": {
    "expected_pages": 3,
    "expected_svgs": 2,
    "required_anchors": [
      "ARCH-2027-V1.0",
      "query_normalizer",
      "hybrid_retriever",
      "cross_reranker",
      "fallback_guard"
    ],
    "forbidden_literals": ["password", "API_KEY", "SECRET_KEY"],
    "forbidden_regex": ["\\b(?:192\\.168|10\\.10)\\.\\d+\\.\\d+\\b"]
  }
}
