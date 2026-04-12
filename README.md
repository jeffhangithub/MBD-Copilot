<!--
================================================================================
文件: README.md
版本: 2026-04-11
--------------------------------------------------------------------------------
功能说明:
  MBD Copilot 项目的主说明文档。中英双语编写，包含:
  - 项目介绍和功能特性
  - 系统要求和安装指南
  - 使用方法和示例
  - 项目结构说明
  - 技术架构和组件说明
  - MCP 工具参考
  - 故障排查指南
  - 开发和打包说明

被主程序调用:
  否 - 纯文档文件，不被任何代码引用

死代码:
  否 - 文档文件
================================================================================
-->

# MBD Copilot

MBD Copilot is an AI assistant embedded in the MATLAB desktop environment, designed for Model-Based Design (MBD) workflows. It leverages Claude API's LLM capabilities through the MATLAB MCP (Model Context Protocol) interface to drive MATLAB and Simulink modeling assistance.

## Features

- **AI-Powered Chat Interface** - Simulink Copilot-style AI chat UI
- **MATLAB MCP Integration** - Direct control of MATLAB and Simulink via MATLAB MCP Core Server
- **Real-Time Code Execution** - Drive Simulink window operations within conversations
- **Modern UI** - Chat interface with light/dark theme switching, similar to Simulink Copilot
- **Session Management** - Multi-session switching, history saving and loading
- **Tool Registry** - Built-in tools for Simulink context reading and MCP tool routing

## System Requirements

- MATLAB R2020b or later
- Windows / macOS / Linux
- Claude API key (Anthropic or third-party distribution platform)
- MATLAB MCP Core Server binary

## Installation

### 1. Clone the Repository

```bash
git clone https://github.com/yourusername/MBD-Copilot.git
cd MBD-Copilot
```

### 2. Download MATLAB MCP Server

Download the MCP server binary for your operating system:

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

Place the downloaded binary in the project root directory.

### 3. Launch MATLAB and Add Path

```matlab
cd('path/to/MBD-Copilot')
run('startup_MBDCopilot.m')
```

### 4. Configure Settings

On first run, configure via the Settings button:

```matlab
MBDCopilot.run()
```

Settings include:
- **API Key**: Your Claude API key
- **MCP Binary Path**: Full path to the MCP server binary
- **MATLAB Root** (optional): MATLAB installation path
- **Display Mode**: `desktop` or `nodesktop`
- **Theme**: `dark` or `light`

## Usage

### Launch the Application

```matlab
MBDCopilot.run()
```

Or for standalone window mode:

```matlab
MBDCopilot.run('standalone')
```

### Chat Examples

```
Create a simple Simulink model
```

```
Analyze this Simulink model's functionality
```

```
How to implement a state machine using Stateflow?
```

```
Create a PID model
```

### Attach Simulink Model

Click **Attach Model** to attach the currently open Simulink model. The AI will access model information.

### Session Management

- **New Session**: Click `+ New Session` button
- **Switch Session**: Click on a session in the left sidebar
- **Delete Session**: Select a session and click `Delete Session`
- Sessions auto-save to `<prefdir>/MBDCopilot/sessions/`

### Theme Switching

Select `Theme` as `dark` or `light` in Settings.

## Project Structure

```
MBD-Copilot/
├── MBDCopilot.m                  # Main application class
├── startup_MBDCopilot.m         # Startup script
├── test_mcp_connection.m         # MCP connection diagnostics
├── quick_mcp_test.m             # Quick MCP test
├── debug_mcp.m                  # MCP debugging utilities
├── src/
│   └── +mbdc/
│       ├── ClaudeClient.m       # Claude API HTTP client
│       ├── MCPBridge.m          # MCP protocol stdio bridge
│       ├── AgentLoop.m          # Agent conversation loop
│       ├── ConversationSession.m # Single session handling
│       ├── SessionManager.m     # Multi-session persistence
│       ├── SettingsManager.m    # Settings management
│       ├── SettingsDialog.m     # Settings dialog UI
│       ├── ThemeManager.m       # Theme colors management
│       ├── ToolRegistry.m       # Tool registration
│       └── SimulinkContextReader.m # Simulink context reader
├── resources/
│   └── chat_view.html          # Chat interface HTML/CSS/JS
├── Doc/
│   ├── MATLAB MCP README.md     # Official MATLAB MCP documentation
│   ├── MCP_Configuration_Guide.md
│   └── MCP_Troubleshooting.md
└── packaging/
    └── build_toolbox.m         # Toolbox packaging script
```

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      MBDCopilot UI                          │
│  (MATLAB App Designer + HTML/JavaScript Chat Interface)     │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                      AgentLoop                              │
│         (Conversation orchestration, tool routing)          │
└──────────┬─────────────────────────────────┬───────────────┘
           │                                 │
┌──────────▼──────────┐         ┌────────────▼────────────────┐
│    ClaudeClient     │         │       MCPBridge              │
│  (Claude API HTTP   │         │  (JSON-RPC 2.0 stdio)        │
│   client)           │         │                              │
└──────────┬──────────┘         └────────────┬────────────────┘
           │                                 │
           ▼                                 ▼
┌──────────────────────┐         ┌────────────────────────────┐
│   Claude API         │         │  MATLAB MCP Core Server    │
│   (Anthropic/        │         │  (MATLAB/Simulink control) │
│   OpenRouter)        │         │                            │
└──────────────────────┘         └────────────────────────────┘
```

### Component Overview

- **MBDCopilot** - Main app class managing UI and backend coordination
- **ClaudeClient** - HTTP client for Anthropic Messages API, supports OpenRouter compatibility
- **MCPBridge** - JSON-RPC 2.0 client over stdio for MATLAB MCP Core Server
- **AgentLoop** - Orchestrates conversation turns, tool execution, and callbacks
- **ConversationSession** - Handles message history for a single session
- **SessionManager** - Manages multiple session persistence
- **ToolRegistry** - Registers and routes tools to Claude
- **SimulinkContextReader** - Reads current Simulink model context

## MCP Tools

The following tools are available via MATLAB MCP Core Server:

| Tool | Description |
|------|-------------|
| `detect_matlab_toolboxes` | Returns installed MATLAB and toolbox versions |
| `check_matlab_code` | Static code analysis on MATLAB scripts |
| `evaluate_matlab_code` | Evaluates MATLAB code string |
| `run_matlab_file` | Executes a MATLAB .m script file |
| `run_matlab_test_file` | Runs MATLAB unit test files |

## Troubleshooting

### MCP Connection Timeout

See the documentation in `Doc/`:
- [MCP Configuration Guide](Doc/MCP_Configuration_Guide.md)
- [MCP Troubleshooting](Doc/MCP_Troubleshooting.md)

Or run the diagnostic script:

```matlab
test_mcp_connection()
```

### Settings Dialog Won't Open

```matlab
% Reset all settings
mbdc.SettingsManager.reset()

% Manual configuration
mbdc.SettingsManager.set('APIKey', 'your-api-key');
mbdc.SettingsManager.set('MCPBinaryPath', 'path/to/mcp-server');
```

## Development

### Run Tests

```matlab
% Test MCP connection
test_mcp_connection()

% Quick MCP test
quick_mcp_test()
```

### Build Toolbox

```matlab
cd packaging
build_toolbox
```

## License

[MIT License](LICENSE)

---

# 中文说明 / Chinese

MBD Copilot 是一个嵌入在 MATLAB 桌面环境中的 AI 助手，专为基于模型的设计（Model-Based Design, MBD）工作流程设计。它通过 Claude API 调用 LLM 的能力，结合 MATLAB MCP（Model Context Protocol）接口，驱动 MATLAB 和 Simulink 工具进行建模辅助。

## 功能特性

- **AI 驱动的对话界面** - 仿 Simulink Copilot 界面风格实现的 AI 聊天 UI
- **MATLAB MCP 集成** - 通过 MATLAB MCP Core Server 接口直接控制 MATLAB 和 Simulink
- **实时代码执行** - 在对话中驱动 Simulink 窗口的操作
- **现代化 UI** - 支持亮色/暗色主题切换，类似 Simulink Copilot
- **会话管理** - 支持多会话切换、历史记录保存和加载
- **工具注册** - 内置 Simulink 上下文读取和 MCP 工具路由功能

## 系统要求

- MATLAB R2020b 或更高版本
- Windows / macOS / Linux
- Claude API 密钥（Anthropic 或第三方分发平台）
- MATLAB MCP Core Server 二进制文件

## 安装

### 1. 克隆仓库

```bash
git clone https://github.com/yourusername/MBD-Copilot.git
cd MBD-Copilot
```

### 2. 下载 MATLAB MCP Server

根据操作系统下载对应的 MCP 服务器：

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

首次运行时点击 Settings 按钮进行配置：

```matlab
MBDCopilot.run()
```

配置项包括：
- **API Key**: 你的 Claude API 密钥
- **MCP Binary Path**: MCP 服务器二进制文件的完整路径
- **MATLAB Root**（可选）: MATLAB 安装路径
- **Display Mode**: `desktop` 或 `nodesktop`
- **Theme**: `dark` 或 `light`

## 使用方法

### 启动应用

```matlab
MBDCopilot.run()
```

或独立窗口模式：

```matlab
MBDCopilot.run('standalone')
```

### 对话示例

```
创建一个简单的 Simulink 模型
```

```
分析这个 Simulink 模型的功能
```

```
如何使用 Stateflow 实现状态机？
```

```
创建一个 PID 模型
```

### 附加 Simulink 模型

点击 **Attach Model** 按钮可附加当前打开的 Simulink 模型，AI 将能够访问模型信息。

### 会话管理

- **新建会话**: 点击 `+ New Session` 按钮
- **切换会话**: 点击左侧会话列表中的会话
- **删除会话**: 选择会话后点击 `Delete Session`
- 会话自动保存在 `<prefdir>/MBDCopilot/sessions/` 目录

### 主题切换

在 Settings 中将 `Theme` 设置为 `dark` 或 `light`。

## 项目结构

```
MBD-Copilot/
├── MBDCopilot.m                  # 主应用类
├── startup_MBDCopilot.m          # 启动脚本
├── test_mcp_connection.m          # MCP 连接诊断工具
├── quick_mcp_test.m              # 快速 MCP 测试
├── debug_mcp.m                   # MCP 调试工具
├── src/
│   └── +mbdc/
│       ├── ClaudeClient.m        # Claude API HTTP 客户端
│       ├── MCPBridge.m           # MCP 协议 stdio 桥接
│       ├── AgentLoop.m           # Agent 对话循环
│       ├── ConversationSession.m # 单会话处理
│       ├── SessionManager.m      # 多会话持久化管理
│       ├── SettingsManager.m     # 设置管理
│       ├── SettingsDialog.m      # 设置对话框
│       ├── ThemeManager.m        # 主题颜色管理
│       ├── ToolRegistry.m        # 工具注册
│       └── SimulinkContextReader.m # Simulink 上下文读取
├── resources/
│   └── chat_view.html           # 聊天界面 HTML/CSS/JS
├── Doc/
│   ├── MATLAB MCP README.md      # 官方 MATLAB MCP 文档
│   ├── MCP_Configuration_Guide.md
│   └── MCP_Troubleshooting.md
└── packaging/
    └── build_toolbox.m           # 工具箱打包脚本
```

## 技术架构

```
┌─────────────────────────────────────────────────────────────┐
│                      MBDCopilot UI                          │
│           (MATLAB App Designer + HTML/JavaScript 聊天界面)  │
└──────────────────────────┬──────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────┐
│                       AgentLoop                              │
│              (对话编排、工具路由)                            │
└──────────┬─────────────────────────────────┬───────────────┘
           │                                 │
┌──────────▼──────────┐         ┌────────────▼────────────────┐
│    ClaudeClient     │         │        MCPBridge              │
│  (Claude API HTTP  │         │    (JSON-RPC 2.0 stdio)       │
│   客户端)           │         │                              │
└──────────┬──────────┘         └────────────┬────────────────┘
           │                                 │
           ▼                                 ▼
┌──────────────────────┐         ┌────────────────────────────┐
│    Claude API        │         │   MATLAB MCP Core Server     │
│ (Anthropic/         │         │    (MATLAB/Simulink 控制)    │
│  OpenRouter)        │         │                             │
└──────────────────────┘         └────────────────────────────┘
```

### 组件说明

- **MBDCopilot** - 管理 UI 和后端协调的主应用类
- **ClaudeClient** - Anthropic Messages API 的 HTTP 客户端，支持 OpenRouter 兼容
- **MCPBridge** - 通过 stdio 与 MATLAB MCP Core Server 通信的 JSON-RPC 2.0 客户端
- **AgentLoop** - 编排对话轮次、工具执行和回调
- **ConversationSession** - 处理单个会话的消息历史
- **SessionManager** - 管理多个会话的持久化
- **ToolRegistry** - 向 Claude 注册和路由工具
- **SimulinkContextReader** - 读取当前 Simulink 模型上下文

## MCP 工具

通过 MATLAB MCP Core Server 可用以下工具：

| 工具 | 说明 |
|------|------|
| `detect_matlab_toolboxes` | 返回已安装的 MATLAB 和工具箱版本 |
| `check_matlab_code` | 对 MATLAB 脚本进行静态代码分析 |
| `evaluate_matlab_code` | 执行 MATLAB 代码字符串 |
| `run_matlab_file` | 执行 MATLAB .m 脚本文件 |
| `run_matlab_test_file` | 运行 MATLAB 单元测试文件 |

## 故障排查

### MCP 连接超时

参考 `Doc/` 目录下的文档：
- [MCP Configuration Guide](Doc/MCP_Configuration_Guide.md)
- [MCP Troubleshooting](Doc/MCP_Troubleshooting.md)

或运行诊断脚本：

```matlab
test_mcp_connection()
```

### 设置对话框无法打开

```matlab
% 重置所有设置
mbdc.SettingsManager.reset()

% 手动配置
mbdc.SettingsManager.set('APIKey', 'your-api-key');
mbdc.SettingsManager.set('MCPBinaryPath', 'path/to/mcp-server');
```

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

## 许可证

[MIT License](LICENSE)

## 致谢

- [Anthropic Claude](https://www.anthropic.com/) - AI 模型
- [MATLAB MCP Core Server](https://github.com/matlab/matlab-mcp-core-server) - MCP 集成
- [Model Context Protocol](https://modelcontextprotocol.io/) - 协议规范

---

## Acknowledgments

- [Anthropic Claude](https://www.anthropic.com/) - AI model
- [MATLAB MCP Core Server](https://github.com/matlab/matlab-mcp-core-server) - MCP integration
- [Model Context Protocol](https://modelcontextprotocol.io/) - Protocol specification
