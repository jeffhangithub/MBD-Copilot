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
