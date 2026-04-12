# MBD-Copilot 安全防护与自检机制

**日期**：2026-04-12
**来源**：Claude Code Hook 配置实践
**状态**：idea（待评审）

## 1. 需求背景

在 Claude Code 开发环境中，"Vibe coding" 模式存在以下风险：
- Agent 执行 `rm -rf` 等破坏性命令导致项目文件丢失
- 死循环导致上下文爆炸或资源耗尽
- Agent 忽略 CLAUDE.md 规则（约 70% 遵循率）
- Git 分支被意外操作导致历史丢失

**教训**：仅靠规则文档（rules.md）不足以保证安全，必须有**多层硬防护机制**。

## 2. 功能需求描述

MBD-Copilot 需要一套完整的安全防护系统，确保：
1. **危险命令拦截**：禁止执行破坏性操作（删除、重置、关闭等）
2. **Git 分支保护**：防止在 main 分支直接操作，所有修改在独立分支进行
3. **Checkpoint 机制**：每次重大操作前自动创建 Git checkpoint
4. **自检机制**：每次启动时验证防护系统有效性
5. **循环限制**：防止 Agent 进入死循环

## 3. 安全防护层次设计

| 层级 | 机制 | 实现方式 | 优先级 |
|------|------|----------|--------|
| L1 | Git 分支保护 | 强制在独立分支工作，禁止 main 分支操作 | 必须 |
| L2 | 危险命令拦截 | PreToolUse Hook，运行时拦截 rm/delete/reset 等 | 必须 |
| L3 | Checkpoint 强制 | 每次修改前自动 git commit | 必须 |
| L4 | 循环步数限制 | ReAct 循环 maxSteps=8 硬限制 | 必须 |
| L5 | Session 限制 | 用户确认机制、暂停/停止按钮 | 推荐 |

## 4. 危险命令拦截清单

```matlab
dangerousPatterns = {
    'rm -rf', 'rm -r', 'rm -f',    % 文件删除
    'delete ', 'delete('              % MATLAB delete
    'reset --hard', 'git reset --hard', % Git 重置
    'clear all', 'close all',         % 清除/关闭
    'matlab.engine.terminate',        % MATLAB Engine 关闭
    'rmdir', 'delete recursive'        % 目录删除
};
```

## 5. 自检机制设计

### 5.1 启动自检（startupCheck）

每次打开 MBD-Copilot 时自动执行：

```
1. 检查当前 Git 分支是否为实验分支
2. 检查是否有未提交的 checkpoint
3. 测试危险命令拦截是否生效（执行测试命令）
4. 检查 MCP 连接状态
5. 检查 MATLAB/Simulink 可用性
```

### 5.2 自检结果展示

```matlab
% MBD-Copilot Startup Check
% ========================================
% [PASS] Git Branch: agent-experiment/20260412
% [PASS] Checkpoint: Last commit 2 hours ago
% [FAIL] Hook Status: Not Active
% [PASS] MCP Connection: Connected
% [PASS] MATLAB: R2026a
% ========================================
% WARNING: 1 issue detected
% Run: startupRepair() to fix issues
```

### 5.3 自检修复操作

```matlab
function startupRepair()
    % 1. 修复 Git 分支（如在 main）
    % 2. 创建 checkpoint
    % 3. 重新注册 hook
    % 4. 验证修复结果
end
```

## 6. Hook 拦截实现方案

### 方案 A：PowerShell PreToolUse Hook（Claude Code 集成）

```powershell
# C:\Users\Administrator\.claude\hooks\PreToolUse\block-destructive.ps1
# 检查命令参数，拦截危险模式
param($toolName, $argsJson)
# ... 危险模式匹配逻辑
```

**问题**：Hook 配置格式与 Claude Code 实际行为存在差异，需进一步调试。

### 方案 B：MBD-Copilot 内部拦截（备选）

如果 Claude Code Hook 无法可靠工作，在 MBD-Copilot 内部实现拦截：

```matlab
methods (Static)
    function result = checkDangerousCommand(cmd)
        dangerous = {'rm -rf', 'delete ', 'reset', ...};
        for pattern = dangerous
            if contains(lower(cmd), pattern)
                result = struct('decision','deny','reason',pattern);
                return;
            end
        end
        result = struct('decision','allow');
    end
end
```

## 7. 用户交互设计

### 启动流程

```
MBD-Copilot 启动
    ↓
执行 startupCheck()
    ↓
显示自检结果面板
    ├─ 全部通过 → 正常启动
    ├─ 有警告 → 显示警告面板，用户选择"继续"或"修复"
    └─ 严重问题 → 阻塞启动，要求用户修复
```

### 运行中保护

- ReAct 循环步数实时显示
- "暂停迭代"按钮
- "终止 Agent"按钮
- 每步执行后自动 git status 汇报

## 8. 开发优先级

| 阶段 | 内容 | 优先级 |
|------|------|--------|
| 1 | Git 分支保护（强制创建实验分支） | P0 |
| 2 | Checkpoint 机制（自动 git commit） | P0 |
| 3 | 危险命令拦截（内部拦截器） | P0 |
| 4 | 启动自检系统 | P1 |
| 5 | Claude Code Hook 集成 | P2 |
| 6 | UI 保护按钮（暂停/终止） | P1 |

## 9. 验收标准

1. **安全验收**：执行 `rm -rf src` 时，Agent 拒绝执行并提示
2. **分支验收**：无法在 main 分支进行任何修改操作
3. **自检验收**：每次启动时正确显示防护状态
4. **循环验收**：ReAct 循环超过 8 步时自动暂停

## 10. 相关文件

- `C:\Users\Administrator\.claude\hooks\PreToolUse\block-destructive.ps1` - PowerShell Hook（调试中）
- `C:\Users\Administrator\.claude\settings.local.json` - Hook 配置
- `.claude\rules.md` - 安全规则文档
- `src\+mbdc\AgentLoop.m` - ReAct 循环（含 maxSteps 限制）
- `src\+mbdc\MCPBridge.m` - 工具执行（含命令检查）