# MBD Copilot

MBD Copilot 是一个嵌入在 MATLAB 桌面环境中的 AI 助手，专为 Model-Based Design (MBD) 工作流程设计。它通过 Claude API 和 MATLAB MCP (Model Context Protocol) 提供智能的 MATLAB 和 Simulink 支持。

## 功能特性

- 🤖 **AI 驱动的对话界面** - 基于 Claude API 的自然语言交互
- 🔧 **MATLAB MCP 集成** - 通过 MCP 协议直接控制 MATLAB 和 Simulink
- 💬 **实时代码执行** - 在对话中直接运行 MATLAB 代码
- 🎨 **现代化 UI** - 深色主题的聊天界面，类似 Simulink Copilot
- 📝 **会话管理** - 支持多会话和历史记录

## 系统要求

- MATLAB R2020b 或更高版本
- Windows / macOS / Linux
- Claude API 密钥（Anthropic）
- MATLAB MCP Core Server

## 安装

### 1. 克隆仓库

```bash
git clone https://github.com/yourusername/MBD-Copilot.git
cd MBD-Copilot
```

### 2. 下载 MATLAB MCP Server

根据你的操作系统下载对应的 MCP 服务器：

**Windows:**
```
https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-win64.exe
```

**macOS (Apple Silicon):**
```bash
curl -L -o matlab-mcp-core-server https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-maca64
chmod +x matlab-mcp-core-server
```

**macOS (Intel):**
```bash
curl -L -o matlab-mcp-core-server https://github.com/matlab/matlab-mcp-core-server/releases/latest/download/matlab-mcp-core-server-maci64
chmod +x matlab-mcp-core-server
```

将下载的二进制文件放在项目根目录。

### 3. 启动 MATLAB 并添加路径

```matlab
cd('path/to/MBD-Copilot')
run('startup_MBDCopilot.m')
```

### 4. 配置设置

首次运行时，需要配置：

```matlab
MBDCopilot.run()
```

点击 **Settings** 按钮，配置：
- **API Key**: 你的 Claude API 密钥
- **MCP Binary Path**: MCP 服务器二进制文件的完整路径
- **MATLAB Root** (可选): MATLAB 安装路径
- **Display Mode**: `desktop` 或 `nodesktop`

## 使用方法

### 启动应用

```matlab
MBDCopilot.run()
```

### 基本对话

在聊天界面中输入问题或指令：

```
创建一个简单的 Simulink 模型
```

```
帮我分析这段代码的性能
```

```
如何使用 Stateflow 实现状态机？
```

### 附加 Simulink 模型

点击 **Attach Model** 按钮，选择当前打开的 Simulink 模型，AI 将能够访问模型信息。

## 故障排查

### MCP 连接超时

如果遇到 MCP 初始化超时问题，请参考：

- [MCP Configuration Guide](Doc/MCP_Configuration_Guide.md) - 完整配置指南
- [MCP Troubleshooting](Doc/MCP_Troubleshooting.md) - 故障排查手册

或运行诊断脚本：

```matlab
test_mcp_connection()
```

### Settings 窗口打不开

```matlab
% 重置所有设置
mbdc.SettingsManager.reset()

% 手动配置
mbdc.SettingsManager.set('APIKey', 'your-api-key');
mbdc.SettingsManager.set('MCPBinaryPath', 'path/to/mcp-server');
```

## 项目结构

```
MBD-Copilot/
├── MBDCopilot.m              # 主应用类
├── startup_MBDCopilot.m      # 启动脚本
├── test_mcp_connection.m     # MCP 连接诊断工具
├── quick_mcp_test.m          # 快速 MCP 测试
├── src/
│   └── +mbdc/
│       ├── ClaudeClient.m    # Claude API 客户端
│       ├── MCPBridge.m       # MCP 协议桥接
│       ├── AgentLoop.m       # Agent 循环逻辑
│       ├── ConversationSession.m  # 会话管理
│       ├── SettingsManager.m # 设置管理
│       ├── SettingsDialog.m  # 设置对话框
│       ├── ToolRegistry.m    # 工具注册
│       └── SimulinkContextReader.m  # Simulink 上下文读取
├── resources/
│   └── chat.html             # 聊天界面 HTML
├── Doc/
│   ├── MATLAB MCP README.md  # MATLAB MCP 官方文档
│   ├── MCP_Configuration_Guide.md  # 配置指南
│   └── MCP_Troubleshooting.md      # 故障排查
└── packaging/
    └── build_toolbox.m       # 工具箱打包脚本
```

## 技术架构

- **前端**: MATLAB App Designer + HTML/JavaScript 聊天界面
- **后端**: MATLAB 类系统
- **AI**: Claude API (Anthropic)
- **工具集成**: MATLAB MCP Core Server
- **通信协议**: JSON-RPC 2.0 over stdio

## 开发

### 运行测试

```matlab
% 测试 MCP 连接
test_mcp_connection()

% 快速 MCP 测试
quick_mcp_test()
```

### 打包工具箱

```matlab
cd packaging
build_toolbox
```

## 贡献

欢迎提交 Issue 和 Pull Request！

## 许可证

[MIT License](LICENSE)

## 致谢

- [Anthropic Claude](https://www.anthropic.com/) - AI 模型
- [MATLAB MCP Core Server](https://github.com/matlab/matlab-mcp-core-server) - MCP 集成
- [Model Context Protocol](https://modelcontextprotocol.io/) - 协议规范

## 联系方式

如有问题或建议，请提交 [GitHub Issue](https://github.com/yourusername/MBD-Copilot/issues)。

---

**注意**: 使用本工具需要有效的 Claude API 密钥和 MATLAB 许可证。
