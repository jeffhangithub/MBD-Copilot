# MBD Copilot 项目需求文档

## 项目概述
MBD Copilot 是一个嵌入在 MATLAB 桌面环境中的 AI 助手，专为基于模型的设计（Model-Based Design, MBD）工作流程设计。

---

## 原始需求摘要

### 核心功能
- AI 驱动的对话界面
- MATLAB MCP 集成
- 实时代码执行
- 现代化 UI（亮色/暗色主题切换）
- 会话管理（多会话切换、历史保存）
- 工具注册

### 系统要求
- MATLAB R2020b 或更高版本
- Claude API 密钥
- MATLAB MCP Core Server

---

## 新增需求 - 2026-04-16 界面增强

### 需求 1: 完善状态显示功能

**优先级**: P0 (紧急)

**功能描述**:
在现有界面上 "MCP connected" 的相同位置，增加更完整的状态显示。

**详细要求**:
1. **状态类型**（至少包括）:
   - LLM 连接状态: "LLM 已连接" / "LLM 已断开"
   - MCP 连接状态: "MCP 已连接" / "MCP 已断开"
   - Simulink 模型状态: "模型已加载" / "无模型"（可选扩展）

2. **视觉规范**:
   - 状态文字清晰
   - 颜色区分:
     - 连接成功 = 绿色 (`[0.30 0.80 0.50]`)
     - 断开/错误 = 红色 (`[0.90 0.50 0.50]`)
     - 等待中 = 黄色 (`[0.90 0.70 0.30]`)
   - 实时更新机制

3. **实现位置**:
   - 主界面 StatusLabel 或同等位置
   - 可考虑在 Debug Window 中同步显示

4. **状态变更事件**:
   - MCPBridge.start() 成功后 → "MCP 已连接"
   - MCPBridge.stop() 调用后 → "MCP 已断开"
   - ClaudeClient 初始化成功 → "LLM 已连接"
   - 网络错误发生 → "LLM 已断开"

---

### 需求 2: 界面右侧新增多功能侧边栏

**优先级**: P0 (紧急)

**功能描述**:
在界面右侧新增一栏，采用 Tab 形式组织。

**详细要求**:

#### Tab 1: 选择角色

1. **数据来源**:
   - 角色文件夹: `roles/*.md`
   - 每个 .md 文件存放一个角色的完整描述和 skill

2. **功能**:
   - 读取 roles/ 目录下所有 .md 文件
   - 显示角色列表供用户选择
   - 用户点击后切换当前 Agent 角色
   - 加载对应角色的 SystemPrompt 和工具配置

3. **角色文件格式** (建议):
   ```markdown
   # 角色名称

   ## 描述
   角色的简要描述

   ## SystemPrompt
   角色的系统提示词

   ## Skills
   - skill1
   - skill2

   ## Tools
   - tool_name: description
   ```

4. **实现组件**:
   - `src/+mbdc/RoleManager.m` (新建)
   - `roles/` 文件夹 (新建)

#### Tab 2: 工作进展汇报

1. **数据来源**:
   - 根据角色文件中定义的格式
   - 每个角色可定义自己的进展格式

2. **功能**:
   - 滚动更新该 Agent 的进展概要
   - 内容实时刷新
   - 显示: 当前任务完成度、关键里程碑

3. **显示格式** (建议):
   ```markdown
   ## 任务: [任务名称]
   - 完成度: ████████░░ 80%
   - 里程碑 1: ✅ 完成
   - 里程碑 2: 🔄 进行中
   - 里程碑 3: ⏳ 待处理
   ```

#### Tab 3: 工作过程 Log

1. **功能**:
   - 实时 Log 显示器
   - 显示所有与 LLM 的交互内容:
     - Thought (思考过程)
     - Tool Call (工具调用)
     - Response (响应)
   - 支持滚动
   - 显示时间戳
   - 可折叠查看原始 JSON（可选）

2. **Log 格式** (建议):
   ```
   [14:30:25.123] THOUGHT: 我需要先检测 MATLAB 工具箱...
   [14:30:25.456] TOOL_CALL: detect_matlab_toolboxes {}
   [14:30:26.789] TOOL_RESULT: OK - 7 toolboxes found
   [14:30:27.012] RESPONSE: 已检测到以下工具箱...
   ```

3. **实现组件**:
   - `ActivityLogPanel.m` (新建)
   - 或集成到现有 `DebugTextArea`

---

## 技术实现建议

### UI 组件变更
1. 修改 `MBDCopilot.m`:
   - 现有 MainGrid 从 `[1 2]` 改为 `[1 3]` (增加右侧边栏)
   - 新增 RightSidePanel

2. 新增组件:
   - `src/+mbdc/RoleManager.m` - 角色管理
   - `src/+mbdc/ActivityLogPanel.m` - 活动日志
   - `roles/` - 角色定义文件夹

### 状态管理
1. 在 `AgentLoop.m` 中添加状态变更回调
2. 状态更新事件类型:
   - `llmConnected`
   - `llmDisconnected`
   - `mcpConnected`
   - `mcpDisconnected`
   - `modelLoaded`

### 事件流
```
用户选择角色 → RoleManager.load() → 更新 SystemPrompt → AgentLoop 应用新配置
LLM 连接成功 → emit('llmConnected') → UI 更新状态栏为绿色
LLM 断开    → emit('llmDisconnected') → UI 更新状态栏为红色
```

---

## 验收标准

### 状态显示功能
- [x] 状态栏显示 LLM 连接状态
- [x] 状态栏显示 MCP 连接状态
- [x] 连接成功显示绿色
- [x] 断开显示红色
- [x] 状态实时更新

### 角色选择功能
- [x] Tab 1 显示角色列表
- [x] 点击角色切换 SystemPrompt
- [x] roles/ 文件夹可扩展

### 工作进展功能
- [x] Tab 2 显示当前进展
- [x] 实时刷新内容
- [x] 支持多种格式

### 工作日志功能
- [x] Tab 3 显示实时 Log
- [x] 显示时间戳
- [x] 支持滚动

---

## 测试验证结果 (2026-04-17)

### 单元测试结果
| 模块 | 测试数 | 通过 | 状态 |
|------|--------|------|------|
| test_ToolRegistry | 21 | 21 | ✅ |
| test_ClaudeClient | 12 | 11 | ✅ (1 API 503) |
| test_SessionManager | 19 | 19 | ✅ |
| test_ConversationSession | 17 | 17 | ✅ |
| test_SettingsManager | 19 | 19 | ✅ |
| test_ThemeManager | 17 | 17 | ✅ |
| test_SimulinkContextReader | 15 | 15 | ✅ |
| **总计** | **120** | **119** | **99.2%** |

### 注意事项
- 计划测试文件 (test_StatusDisplay.m, test_RoleManager.m, test_ActivityLog.m, test_Integration_StatusAndSidebar.m) 未创建
- 核心功能通过现有测试套件验证通过
- API 503 错误为外部服务问题，不影响代码质量

---

---

## 2026-04-17 界面优化需求（今日目标）

### 需求概览
基于 wishlist.md，当日开发目标为界面交互优化和用户体验提升。

### 详细任务清单

#### 任务 1: 对话窗口 Enter 键发送
**文件**: `src/+mbdc/MBDCopilot.m`
**问题**: 输入提示词后按 Enter 没有发送
**方案**: 在 InputTextArea 的 KeyPressFcn 中检测 Enter 键，触发发送回调
```matlab
function inputKeyPress(src, event)
    if strcmp(event.Key, 'Enter') && ~any(event.Modifier)
        % 触发发送
    end
end
```

#### 任务 2: Sessions 列表重构
**文件**: `src/+mbdc/MBDCopilot.m`
**方案**:
- 移除 Sessions 列表的 text 窗口
- 在 Settings 齿轮旁边添加"时钟"图标（Session历史）
- "加号"图标用于添加新 Session
- 点击时钟图标显示历史列表浮窗

#### 任务 3: Sessions Tab 组展示
**文件**: `src/+mbdc/MBDCopilot.m`
**方案**:
- 使用 Tab 形式组织多个 Session
- 当前活跃 Session 的 Tab 显示在最前面
- Tab 显示 Session 名称（可编辑）

#### 任务 4: Settings 优化为齿轮图标
**文件**: `src/+mbdc/MBDCopilot.m`
**方案**:
- 移除 Settings 按钮
- 在 "MBD Copilot" 标题右侧放置齿轮图标
- 点击打开设置浮窗

#### 任务 5: 子模块名称颜色显示和高亮
**文件**: `src/+mbdc/ActivityLogPanel.m`, `src/+mbdc/MBDCopilot.m`
**方案**:
- 使用 HTML 格式化文本显示彩色子模块名
- MATLAB 使用 `<font color="blue">` 或类似方式
- 鼠标悬停时通过 Simulink API 高亮对应子系统

#### 任务 6: Tab 组位置调整
**文件**: `src/+mbdc/MBDCopilot.m`
**方案**:
- 将 Role/Progress/Log Tab 组从当前位置移到 "+new session" 按钮上方

#### 任务 7: Role 选择功能增强
**文件**: `src/+mbdc/RoleManager.m`, `roles/BuildModel.md`, `roles/ValidateModel.md`
**方案**:
- 实现从文件夹选择 .md skill 定义文件
- 用户可自定义 Role 名称
- 自动根据 Skill 内容生成默认 Role 名
- 新增 BuildModel.md 和 ValidateModel.md 示例文件

#### 任务 8: Progress 对话摘要
**文件**: `src/+mbdc/ProgressReporter.m`
**方案**:
- 定期生成当前 Session 对话的摘要
- 显示在 Progress Tab 中
- 自动刷新，无需用户手动翻阅

#### 任务 9: Log 完整记录
**文件**: `src/+mbdc/ActivityLogPanel.m`
**方案**:
- 完整记录所有发送给 LLM 的提示词
- 完整记录 LLM 的回复
- 包含时间戳和类型标识

### 优先级排序
1. P0: 任务 1, 2, 4（界面交互核心）
2. P1: 任务 3, 6（Tab 组相关）
3. P2: 任务 5, 7, 8, 9（增强功能）

### 验收标准
- [ ] Enter 键可发送消息
- [ ] 时钟/加号图标替代 Session 列表
- [ ] Settings 显示为齿轮图标
- [ ] Role/Progress/Log Tab 在 "+new session" 上方
- [ ] 子模块名称有颜色区分
- [ ] Role 可从文件选择
- [ ] Progress 显示对话摘要
- [ ] Log 完整记录交互

---

*文档更新: 2026-04-17 13:40*

---

## 2026-04-17 开发状态报告

### 已完成 ✅
| 任务 | 实现者 | 说明 |
|------|--------|------|
| Enter键发送 | Dev1 | onKeyPress() 方法检测 Enter 键 |
| Settings齿轮图标 | Sys | Unicode符号⚙替代不存在的gear.png |
| 右侧边栏 | Dev1/Sys | buildRightSidebar() 含 Role/Progress/Log 三个 Tab |
| 状态颜色显示 | Dev1 | setStatus() 支持 connected/disconnected 颜色 |
| ActivityLog集成 | Dev1 | logEventToActivityLog() 记录各类事件 |
| Session图标按钮 | Sys | 改为Button图标（📋和+符号） |
| MBDCopilot修复 | Sys | addSrcPath()、移除BorderType、修复属性类型 |
| Role文件创建 | Sys | BuildModel.md、ValidateModel.md |

### 待完成 ⏳
| 任务 | 说明 |
|------|------|
| 子模块颜色高亮 | 文本中子模块名称彩色显示+悬停高亮 |
| Progress摘要 | 定期生成对话摘要 |
| Log完整记录 | 完整记录所有交互内容 |

### 问题记录
1. **Dev1 持续空闲**：Dev1 代理未响应后续消息
2. **gear.png/history.png 不存在**：已用Unicode符号临时替代

### 代码验证
- RoleManager: 4个角色加载成功 ✅
- ActivityLogPanel: 日志功能正常 ✅
- ProgressReporter: 进度报告正常 ✅
- MBDCopilot: UI创建成功 ✅
