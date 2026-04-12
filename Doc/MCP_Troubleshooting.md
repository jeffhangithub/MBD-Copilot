<!--
================================================================================
文件: MCP_Troubleshooting.md
版本: 2026-04-11
路径: Doc/MCP_Troubleshooting.md
--------------------------------------------------------------------------------
功能说明:
  MCP 连接故障排查指南文档。包含:
  - MCP 初始化重试失败的问题诊断
  - Settings 窗口无法打开的解决方案
  - 立即执行的诊断步骤

被主程序调用:
  否 - 纯文档文件，不被任何代码引用

死代码:
  否 - 文档文件
================================================================================
-->

# MCP 连接故障排查指南

## 当前问题

你遇到的问题：
1. MCP 初始化重试失败
2. Settings 窗口打不开

## 立即执行的诊断步骤

### 步骤 1: 运行诊断脚本

在 MATLAB 命令窗口运行：

```matlab
test_mcp_connection()
```

这个脚本会：
- 检查所有配置
- 测试 MCP 二进制文件
- 尝试启动并诊断连接问题
- 显示详细的错误信息

### 步骤 2: 查看详细错误

现在修改后的代码会显示更多信息：
- 初始化进度
- 每10秒的等待状态
- 具体的错误代码和消息

### 步骤 3: 检查 Settings 窗口

尝试打开 Settings：

```matlab
% 方法 1: 通过 MBDCopilot
MBDCopilot.run()
% 然后点击 Settings 按钮

% 方法 2: 直接打开
mbdc.SettingsDialog.open([], @(s) disp(s))
```

如果出错，会在命令窗口显示详细的堆栈跟踪。

## 常见问题和解决方案

### 问题 1: "MCP binary not found"

**原因**: 二进制文件路径未设置或文件不存在

**解决方案**:
```matlab
% 设置正确的路径（Windows 示例）
mbdc.SettingsManager.set('MCPBinaryPath', 'C:\path\to\matlab-mcp-core-server-win64.exe');

% 验证
mbdc.SettingsManager.hasMCPBinary()
```

### 问题 2: "Initialization attempt 1/3 failed"

**可能原因**:
1. MATLAB 未在系统 PATH 中
2. MATLAB 许可证问题
3. MCP 服务器版本不兼容
4. 端口或进程冲突

**解决方案**:

**A. 检查 MATLAB 是否在 PATH 中**:
```matlab
% 在 MATLAB 中运行
[status, result] = system('matlab -batch "disp(''OK'')"');
if status == 0
    disp('MATLAB 在 PATH 中');
else
    disp('MATLAB 不在 PATH 中，需要设置 MATLABRoot');
    mbdc.SettingsManager.set('MATLABRoot', matlabroot);
end
```

**B. 使用 nodesktop 模式加快启动**:
```matlab
mbdc.SettingsManager.set('DisplayMode', 'nodesktop');
```

**C. 手动指定 MATLAB 路径**:
```matlab
mbdc.SettingsManager.set('MATLABRoot', matlabroot);
```

### 问题 3: "Timed out waiting for MCP response"

**原因**: MATLAB 启动时间过长

**解决方案**:
- 现在超时时间已增加到 5 分钟
- 首次启动需要更长时间，请耐心等待
- 查看命令窗口的进度信息

### 问题 4: Settings 窗口打不开

**可能原因**:
1. UI 组件创建失败
2. 设置加载错误
3. 父窗口无效

**解决方案**:

**A. 重置所有设置**:
```matlab
mbdc.SettingsManager.reset()
```

**B. 手动设置必要参数**:
```matlab
mbdc.SettingsManager.set('APIKey', 'your-api-key');
mbdc.SettingsManager.set('BaseURL', 'https://api.anthropic.com');
mbdc.SettingsManager.set('Model', 'claude-sonnet-4-6');
mbdc.SettingsManager.set('MCPBinaryPath', 'C:\path\to\matlab-mcp-core-server-win64.exe');
```

**C. 查看详细错误**:
```matlab
try
    mbdc.SettingsDialog.open([], @(s) disp(s))
catch ME
    disp(ME.message);
    for k = 1:length(ME.stack)
        fprintf('%s (line %d)\n', ME.stack(k).name, ME.stack(k).line);
    end
end
```

## 调试技巧

### 1. 查看 MCP 服务器日志

修改后的代码会在命令窗口显示：
- 初始化进度
- 等待状态（每10秒）
- 收到的通知
- 错误详情

### 2. 手动测试 MCP 二进制

在系统终端（不是 MATLAB）运行：

**Windows (PowerShell)**:
```powershell
& "C:\path\to\matlab-mcp-core-server-win64.exe" --help
```

**macOS/Linux**:
```bash
/path/to/matlab-mcp-core-server --help
```

如果显示帮助信息，说明二进制文件正常。

### 3. 检查 MATLAB 版本

```matlab
version
% 需要 R2020b 或更高版本
```

### 4. 测试基本的 MCP 功能

```matlab
% 创建最小配置
bridge = mbdc.MCPBridge('C:\path\to\matlab-mcp-core-server-win64.exe', ...
    'MATLABRoot', matlabroot, ...
    'DisplayMode', 'nodesktop');

% 启动（会显示详细进度）
bridge.start();

% 如果成功，测试工具
tools = bridge.listTools();
disp(tools);

% 清理
bridge.stop();
```

## 下一步

1. **运行诊断脚本**: `test_mcp_connection()`
2. **查看输出**: 记录所有错误信息
3. **根据错误类型**: 参考上面的解决方案
4. **如果仍然失败**: 提供诊断脚本的完整输出

## 已实施的改进

✅ 启动等待时间: 2秒 → 5秒  
✅ 初始化重试: 0次 → 3次（每次间隔5秒）  
✅ 响应超时: 120秒 → 300秒  
✅ 详细日志: 添加进度和错误信息  
✅ Settings 错误处理: 添加详细堆栈跟踪  
✅ 诊断工具: test_mcp_connection.m  

## 参考

- [MCP Configuration Guide](MCP_Configuration_Guide.md) - 完整配置指南
- [MATLAB MCP README](MATLAB MCP README.md) - 官方文档
- [GitHub Issues](https://github.com/matlab/matlab-mcp-core-server/issues) - 报告问题

---

**更新时间**: 2026-04-09
