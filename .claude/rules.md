# MBD-Copilot 安全与开发规则 (版本: 2026.04.11-v2)

## 一、 核心安全约束（红线）
- **分支保护**：只能在当前 git branch 工作，严禁操作 main 分支。
- **前置检查**：每次修改前，必须先执行 `git status` 并汇报。
- **禁止破坏**：严禁 `rm`、`delete`、`reset --hard`、`clear all`、`close all`。
- **工具隔离**：所有 MATLAB/Simulink 操作必须通过 `matlab_execute` 执行，禁止直接调用底层的 matlab.engine。
- **断点存档**：修改文件前，必须先 `git commit` 当前状态作为 checkpoint。
- **循环限制**：ReAct 步数上限为 8 步，超限必须暂停并报告。

## 二、 物理状态校验准则（Physical Verification Priority）
> **警告**：禁止盲目信任返回值（如 `ans=1`），必须以"物理证据"为准。

- **强制 UI 同步**：所有创建、打开或修改 Simulink 模型的工具调用，必须显式附加 `open_system(modelName)`。确保用户在 GUI 界面中"看得见"变更。
- **闭环验证（Read-After-Write）**：执行任何"写"操作（如 `add_block`, `set_param`, `add_line`）后，Agent **必须自动追加**一个"读"操作（如 `find_system`, `get_param`）来证实更改已生效。
- **证据报告**：在向用户宣布"任务完成"前，必须在 Observation 中展示物理查询的输出证据（如：列出当前模型中的块列表）。

## 三、 项目结构与开发原则
- **代码规范**：核心类位于 `src/+mbdc/`。所有新增功能必须采用**增量扩展**，严禁重构或删除现有代码。
- **目录约束**：Skill 脚本必须存放在 `skills/` 目录。
- **验证策略**：优先使用微型任务验证，严禁直接在大型模型上进行未经测试的修改。

## 四、 交互与报错处理
- **标准响应格式**：Thought (思考) -> Action (计划) -> Tool Call (工具调用) -> Observation (物理反馈)。
- **错误分析**：遇错先分析原因并提出方案，禁止在未改变逻辑的情况下盲目重试。
- **用户介入**：当物理验证持续失败或逻辑冲突时，必须使用 `[NEED_USER_INPUT]` 标记请求人工干预。
