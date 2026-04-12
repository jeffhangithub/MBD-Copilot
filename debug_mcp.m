% =============================================================================
% 文件: debug_mcp.m
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   MCP 通信调试脚本。加载设置，创建 MCPBridge 实例，
%   启动 MCP 服务器并列出可用工具。
%
% 被主程序调用:
%   否 - 独立调试脚本，由用户手动运行
%
% 死代码:
%   否 - 所有代码均被执行
% =============================================================================

%% Debug MCP communication
% This script helps diagnose MCP initialization issues

% Load settings
s = mbdc.SettingsManager.getAll();

if isempty(s.MCPBinaryPath) || ~isfile(s.MCPBinaryPath)
    error('MCP binary path not configured or file not found: %s', s.MCPBinaryPath);
end

% Create MCP bridge with debug
mcp = mbdc.MCPBridge(s.MCPBinaryPath, ...
    'MATLABRoot',  s.MATLABRoot, ...
    'DisplayMode', s.DisplayMode);

fprintf('Starting MCP server...\n');
try
    mcp.start();
    fprintf('SUCCESS: MCP initialized\n');
    tools = mcp.listTools();
    fprintf('Available tools: %d\n', numel(tools));
    for i = 1:numel(tools)
        fprintf('  - %s\n', tools(i).name);
    end
    mcp.stop();
catch ME
    fprintf('FAILED: %s\n', ME.message);
    fprintf('Stack:\n');
    for i = 1:numel(ME.stack)
        fprintf('  %s:%d\n', ME.stack(i).name, ME.stack(i).line);
    end
end
