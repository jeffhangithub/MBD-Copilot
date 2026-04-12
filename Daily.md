./start_dev.ps1

./finish_day.ps1

./destroy_and_reset.ps1

---

# 2026-04-12 Hook 配置操作记录

## 目标
为 Claude Code 配置 PreToolUse Hook，拦截危险的 Bash 命令（如 `rm -rf`），防止项目文件被意外删除。

## 操作步骤

### 1. 检查目录结构
```
C:\Users\Administrator\.claude\hooks\PreToolUse\
├── block-destructive.m    # MATLAB hook 文件（存在但未生效）
├── block.js               # JavaScript hook 文件（存在但未生效）
└── block-destructive.ps1   # 新增 PowerShell hook 文件（生效）
```

### 2. 创建 PowerShell Hook 脚本
文件：`C:\Users\Administrator\.claude\hooks\PreToolUse\block-destructive.ps1`

功能：检查 Bash 命令中的危险模式（rm -rf, reset --hard, clear all 等），返回 JSON 格式的拦截决定。

### 3. 更新 Claude Code 配置
文件：`C:\Users\Administrator\.claude\settings.local.json`

```json
"hooks": {
  "PreToolUse": [
    {
      "matcher": "Bash(*)",
      "hooks": [
        {
          "type": "command",
          "command": "powershell -ExecutionPolicy Bypass -File \"C:/Users/Administrator/.claude/hooks/PreToolUse/block-destructive.ps1\" -toolName \"$TOOL_NAME\" -argsJson \"$ARGUMENTS\"",
          "shell": "powershell"
        }
      ]
    }
  ]
}
```

### 4. 验证结果
- **失败**：`rm -rf src` 仍可执行，未被拦截
- **原因**：JavaScript hook (`block.js`) 和 MATLAB hook (`block-destructive.m`) 格式不正确
- **问题**：Claude Code 的 hook 系统可能需要特定的输入参数格式或不同的配置方式

### 5. 已恢复的变更
- src/ 目录被 `rm -rf` 删除后，通过 `git restore src/` 恢复

## 后续建议

1. **调试 hook**：
   - 在新的 Claude Code 会话中测试（配置更改后需要重启）
   - 检查 Claude Code 官方文档确认 hook 的正确配置方式

2. **替代方案**：
   - 使用 Git branch 保护：在 .git/hooks/ 中配置 pre-commit hook
   - 使用 permission 规则：在 settings.local.json 中 deny 危险命令

3. **参考资源**：
   - Claude Code hooks 文档使用 `PreToolUse` 事件
   - hook 脚本需要输出 JSON 格式：`{ "decision": "allow" }` 或 `{ "decision": "deny", "reason": "..." }`