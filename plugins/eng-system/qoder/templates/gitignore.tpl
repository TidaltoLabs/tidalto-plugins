# 参考项目源码快照（不入库）
_refs/

# 本地 Eval 运行日志（按需忽略；注：并发暂存片段 .eng-pending/ 需随 Worker 分支提交，待单点整合消费后删除）
.eng-eval-logs/

# 构建产物（若产物入库，删除本行）
dist/

# 运行时
node_modules/
.venv/
__pycache__/
*.pyc

# 系统
.DS_Store
