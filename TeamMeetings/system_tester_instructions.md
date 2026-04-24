# 系统测试员指令

---

## 🚨 P0 紧急开发任务清单 (2026-04-16)

### 任务 1: 状态显示功能

| 任务项 | 优先级 | 预估工时 | 依赖 |
|--------|--------|---------|------|
| 1.1 在 MBDCopilot.m 中添加 LLM 状态属性 | P0 | 1h | 无 |
| 1.2 在 AgentLoop.m 中添加状态变更事件发射 | P0 | 1h | 1.1 |
| 1.3 在 MBDCopilot.onAgentEvent() 中处理状态变更 | P0 | 1h | 1.2 |
| 1.4 更新 StatusLabel 显示逻辑（颜色区分） | P0 | 1h | 1.3 |
| 1.5 编写单元测试 test_StatusDisplay.m | P0 | 1h | 1.4 |

**验收标准**:
- 状态栏正确显示 LLM/MCP 连接状态
- 连接成功显示绿色，断开显示红色
- 状态变更实时更新

---

### 任务 2: 右侧多功能侧边栏

#### Tab 1: 角色选择

| 任务项 | 优先级 | 预估工时 | 依赖 |
|--------|--------|---------|------|
| 2.1 创建 `roles/` 文件夹结构 | P0 | 0.5h | 无 |
| 2.2 创建默认角色文件 `roles/default.md` | P0 | 0.5h | 2.1 |
| 2.3 创建 `src/+mbdc/RoleManager.m` | P0 | 2h | 2.1 |
| 2.4 在 MBDCopilot.m 中集成角色选择 Tab | P0 | 2h | 2.3 |
| 2.5 编写单元测试 test_RoleManager.m | P0 | 1h | 2.3 |

#### Tab 2: 工作进展汇报

| 任务项 | 优先级 | 预估工时 | 依赖 |
|--------|--------|---------|------|
| 2.6 创建进展汇报组件 | P1 | 2h | 2.4 |
| 2.7 定义进展格式规范 | P1 | 0.5h | 无 |
| 2.8 集成到右侧边栏 | P1 | 1h | 2.6 |

#### Tab 3: 工作过程 Log

| 任务项 | 优先级 | 预估工时 | 依赖 |
|--------|--------|---------|------|
| 2.9 创建 ActivityLogPanel 组件 | P0 | 2h | 无 |
| 2.10 集成到右侧边栏 | P0 | 1h | 2.9 |
| 2.11 添加时间戳和格式化 | P1 | 1h | 2.10 |
| 2.12 编写单元测试 test_ActivityLog.m | P1 | 1h | 2.9 |

**验收标准**:
- Tab 1: 可选择角色，切换后 SystemPrompt 更新
- Tab 2: 显示当前任务进展，实时刷新
- Tab 3: 实时显示 Log，支持滚动

---

## 📋 开发任务详细说明

### 任务 1.1: 添加 LLM 状态属性

**文件**: `src/+mbdc/AgentLoop.m`

**新增属性**:
```matlab
properties
    LLMStatus    string = "disconnected"  % "connected" | "disconnected"
    MCPStatus    string = "disconnected"
end
```

**新增事件类型**:
- `llmConnected`
- `llmDisconnected`
- `mcpConnected`
- `mcpDisconnected`

---

### 任务 2.3: RoleManager 组件

**文件**: `src/+mbdc/RoleManager.m`

**功能**:
- `loadRoles()` - 加载 roles/ 下所有 .md 文件
- `getRoleNames()` - 获取角色名称列表
- `loadRole(roleName)` - 加载指定角色配置
- `getCurrentRole()` - 获取当前角色

**数据结构**:
```matlab
properties
    RolesFolder  string
    Roles        cell  % struct array of role definitions
    CurrentRole  string
end
```

---

### 任务 2.9: ActivityLogPanel 组件

**文件**: `src/+mbdc/ActivityLogPanel.m`

**功能**:
- `appendLog(type, message)` - 添加日志条目
- `clearLog()` - 清空日志
- `getFormattedLog()` - 获取格式化日志
- `exportJSON()` - 导出原始 JSON

**日志类型**:
- `THOUGHT` - 思考过程
- `TOOL_CALL` - 工具调用
- `TOOL_RESULT` - 工具结果
- `RESPONSE` - 响应
- `ERROR` - 错误

---

## 测试验证计划

### 测试文件清单
1. `test_StatusDisplay.m` - 状态显示测试
2. `test_RoleManager.m` - 角色管理测试
3. `test_ActivityLog.m` - 活动日志测试
4. `test_Integration_StatusAndSidebar.m` - 集成测试

### 测试运行命令
```matlab
runtests test_StatusDisplay.m
runtests test_RoleManager.m
runtests test_ActivityLog.m
runtests test_Integration_*.m
```

---

## 当前测试套件 (历史)

| 模块 | 测试文件 | 测试数量 | 状态 |
|------|---------|---------|------|
| ConversationSession | test_ConversationSession.m | 17 | ✅ 通过 |
| SettingsManager | test_SettingsManager.m | 19 | ✅ 通过 |
| ThemeManager | test_ThemeManager.m | 17 | ✅ 通过 |
| ToolRegistry | test_ToolRegistry.m | 21 | ✅ 通过 |
| SimulinkContextReader | test_SimulinkContextReader.m | 15 | ✅ 通过 |
| SessionManager | test_SessionManager.m | 19 | ✅ 通过 |
| ClaudeClient | test_ClaudeClient.m | 12 | ✅ 通过 |

**历史总计: 120 个单元测试，全部通过**

---

## 反馈和状态更新

### 开发员应完成的里程碑

1. **里程碑 1** (完成后通知系统测试员):
   - [ ] AgentLoop.m 添加状态属性和事件
   - [ ] MBDCopilot.m 状态栏更新逻辑

2. **里程碑 2** (完成后通知系统测试员):
   - [ ] RoleManager.m 实现
   - [ ] roles/ 文件夹和默认角色
   - [ ] Tab 1 角色选择功能

3. **里程碑 3** (完成后通知系统测试员):
   - [ ] Tab 2 工作进展
   - [ ] Tab 3 活动日志

---

*最后更新: 2026-04-16 14:30*
*下一轮测试: 里程碑 1 完成后*
