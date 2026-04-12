<!--
================================================================================
文件: MCP_Configuration_Guide.md
版本: 2026-04-11
路径: Doc/MCP_Configuration_Guide.md
--------------------------------------------------------------------------------
功能说明:
  MCP 配置指南文档。说明 MBD Copilot 在测试 MCP 连接时出现 timeout 错误
  的主要原因及解决方案。

被主程序调用:
  否 - 纯文档文件，不被任何代码引用

死代码:
  否 - 文档文件
================================================================================
-->

# MBD Copilot MCP 配置指南

## 问题诊断

MBD Copilot 在测试 MCP 时出现 timeout 错误的主要原因：

1. **MATLAB 启动时间不足** - 原代码只等待 2 秒，但 MATLAB 完整启动通常需要 10-30 秒
2. **缺少重试机制** - 初始化失败时没有重试
3. **超时时间过短** - 120 秒对于首次启动可能不够

## 已实施的修复

### 1. 增加启动等待时间
- 从 2 秒增加到 5 秒
- 添加进度提示信息

### 2. 添加初始化重试机制
- 最多重试 3 次
- 每次重试间隔 5 秒
- 提供详细的错误信息

### 3. 增加响应超时时间
- 从 120 秒增加到 300 秒（5 分钟）
- 适应 MATLAB 首次启动的情况

## 推荐配置步骤

### 步骤 1: 下载 MATLAB MCP Server

根据你的系统下载对应的二进制文件：

**Windows:**
```
https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-win64.exe
```

**macOS (Apple Silicon):**
```bash
curl -L -o ~/Downloads/matlab-mcp-core-server https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-maca64
chmod +x ~/Downloads/matlab-mcp-core-server
```

**macOS (Intel):**
```bash
curl -L -o ~/Downloads/matlab-mcp-core-server https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-maci64
chmod +x ~/Downloads/matlab-mcp-core-server
```

### 步骤 2: 配置 MBD Copilot 设置

在 MATLAB 中运行：

```matlab
% 打开设置对话框
MBDCopilot

% 或者直接设置
mbdc.SettingsManager.set('MCPBinaryPath', 'C:\path\to\matlab-mcp-core-server-win64.exe');
mbdc.SettingsManager.set('MATLABRoot', matlabroot);  % 可选，指定 MATLAB 路径
mbdc.SettingsManager.set('DisplayMode', 'desktop');  % 或 'nodesktop'
```

### 步骤 3: 验证配置

```matlab
% 检查 MCP 二进制文件是否存在
mbdc.SettingsManager.hasMCPBinary()

% 查看所有设置
mbdc.SettingsManager.getAll()
```

## 推荐的 MCP 参数配置

根据 MATLAB MCP README，以下是推荐的参数：

| 参数 | 推荐值 | 说明 |
|------|--------|------|
| `matlab-root` | `matlabroot` | 指定 MATLAB 安装路径 |
| `initialize-matlab-on-startup` | `true` | 启动时立即初始化 MATLAB（已在代码中设置） |
| `matlab-display-mode` | `desktop` 或 `nodesktop` | desktop 显示界面，nodesktop 后台运行 |
| `disable-telemetry` | `true` | 禁用遥测（已在代码中设置） |

## 故障排查

### 问题 1: "MCP binary not found"
**解决方案:**
- 检查二进制文件路径是否正确
- 确保文件存在且有执行权限（macOS/Linux）

### 问题 2: "Timed out waiting for MCP response"
**解决方案:**
- 首次启动需要更长时间，请耐心等待
- 检查 MATLAB 是否在系统 PATH 中
- 尝试手动启动 MATLAB 确认没有许可证问题

### 问题 3: "MCP server exited immediately"
**解决方案:**
- 检查 MATLAB 版本（需要 R2020b 或更高）
- 确保 MATLAB 已添加到系统 PATH
- 查看错误日志获取详细信息

### 问题 4: 初始化失败
**解决方案:**
- 现在会自动重试 3 次
- 如果仍然失败，检查 MATLAB 许可证
- 尝试设置 `MATLABRoot` 参数明确指定 MATLAB 路径

## 测试 MCP 连接

```matlab
% 创建 MCP Bridge 实例
settings = mbdc.SettingsManager.getAll();
bridge = mbdc.MCPBridge(settings.MCPBinaryPath, ...
    'MATLABRoot', settings.MATLABRoot, ...
    'DisplayMode', settings.DisplayMode);

% 启动服务器（现在会显示进度信息）
bridge.start();

% 列出可用工具
tools = bridge.listTools();
disp(tools);

% 测试调用
result = bridge.callTool('evaluate_matlab_code', struct('code', '2+2'));
disp(result.content);

% 清理
bridge.stop();
```

## 性能优化建议

1. **使用 nodesktop 模式** - 如果不需要 MATLAB GUI，可以加快启动速度
2. **预热 MATLAB** - 设置 `initialize-matlab-on-startup=true`（已默认启用）
3. **指定 MATLAB 路径** - 避免自动搜索，加快启动

## 与 Claude Code 集成

如果要在 Claude Code CLI 中使用 MATLAB MCP：

```bash
claude mcp add --transport stdio matlab -- "C:\path\to\matlab-mcp-core-server-win64.exe" --initialize-matlab-on-startup=true --disable-telemetry=true
```

## 参考资源

- [MATLAB MCP Core Server GitHub](https://github.com/matlab/matlab-mcp-core-server)
- [Model Context Protocol 规范](https://modelcontextprotocol.io/)
- [Claude Code MCP 文档](https://docs.claude.com/en/docs/claude-code/mcp)

---

**修改日期:** 2026-04-09  
**版本:** 1.0
