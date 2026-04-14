% =============================================================================
% 文件: test_agentLoop.m
% 版本: 2026-04-13
% 路径: test_agentLoop.m
% -----------------------------------------------------------------------------
% 功能说明:
%   测试 AgentLoop 的 runReAct 方法
%   使用 MBDCopilot 的 Settings 配置进行真实 API 调用
%
% 使用方法:
%   在 MATLAB 命令窗口运行此脚本
% =============================================================================

fprintf('=== AgentLoop.runReAct 真实测试 ===\n\n');

% 1. 获取 Settings
fprintf('1. 获取配置...\n');
s = mbdc.SettingsManager.getAll();
if isempty(s.APIKey)
    error('API Key 未配置，请在 MBDCopilot Settings 中配置');
end
fprintf('   API Key: %s***\n', s.APIKey(1:min(10,end)));
fprintf('   BaseURL: %s\n', s.BaseURL);
fprintf('   Model: %s\n', s.Model);
fprintf('\n');

% 2. 创建 ClaudeClient
fprintf('2. 创建 ClaudeClient...\n');
claude = mbdc.ClaudeClient(s.APIKey, ...
    'BaseURL',   s.BaseURL, ...
    'Model',     s.Model, ...
    'MaxTokens', s.MaxTokens);
fprintf('   创建成功\n\n');

% 3. 创建 MCPBridge（如果配置了）
fprintf('3. 创建 MCPBridge...\n');
mcp = [];
if ~isempty(s.MCPBinaryPath) && isfile(s.MCPBinaryPath)
    try
        mcp = mbdc.MCPBridge(s.MCPBinaryPath, ...
            'MATLABRoot',  s.MATLABRoot, ...
            'DisplayMode', s.DisplayMode);
        mcp.start();
        fprintf('   MCP 启动成功\n');
    catch ME
        fprintf('   MCP 启动失败: %s\n', ME.message);
        fprintf('   将跳过需要 MCP 的工具\n');
    end
else
    fprintf('   MCP 未配置\n');
end
fprintf('\n');

% 4. 创建 Session 和 AgentLoop
fprintf('4. 创建 AgentLoop...\n');
session = mbdc.ConversationSession();
agent = mbdc.AgentLoop(claude, mcp, session);

% 设置事件回调，显示执行过程
agent.OnEvent = @onEvent;
fprintf('   创建成功\n\n');

% 5. 执行测试任务
fprintf('5. 执行测试任务...\n');
fprintf('   任务: "帮我创建一个名为 TestModel 的 Simulink 模型"\n');
fprintf('   等待 Agent 执行...\n\n');

tic;
try
    result = agent.runReAct('帮我创建一个名为 TestModel 的 Simulink 模型');
    elapsed = toc;
catch ME
    elapsed = toc;
    fprintf('   执行异常: %s\n', ME.message);
    result = [];
end

% 6. 显示结果
fprintf('\n=== 执行结果 ===\n');
fprintf('耗时: %.1f 秒\n', elapsed);

if ~isempty(result)
    fprintf('总步数: %d/%d\n', result.totalSteps, 8);
    fprintf('是否完成: %s\n', mat2str(result.isComplete));
    if ~isempty(result.finalText)
        fprintf('最终文本:\n%s\n', result.finalText);
    else
        fprintf('最终文本: (空)\n');
    end

    fprintf('\n=== History 记录 ===\n');
    for i = 1:numel(result.history)
        h = result.history{i};

        % 获取 action 数量
        if iscell(h.action)
            actionCount = numel(h.action);
        elseif isstruct(h.action)
            actionCount = size(h.action, 2);
        else
            actionCount = 0;
        end

        fprintf('\n--- Step %d ---\n', i);
        fprintf('Action 数量: %d\n', actionCount);

        % Thought
        if ischar(h.thought) && ~isempty(h.thought)
            thoughtStr = strtrim(h.thought);
            if numel(thoughtStr) > 200
                thoughtStr = [thoughtStr(1:200), '...'];
            end
            fprintf('Thought: %s\n', thoughtStr);
        else
            fprintf('Thought: (空)\n');
        end

        % Observation
        if ischar(h.observation) && ~isempty(h.observation)
            obsStr = strtrim(h.observation);
            if numel(obsStr) > 300
                obsStr = [obsStr(1:300), '...'];
            end
            fprintf('Observation:\n%s\n', obsStr);
        else
            fprintf('Observation: (空)\n');
        end
    end
else
    fprintf('执行失败或无结果\n');
end

fprintf('\n=== 测试完成 ===\n');

% 清理
if ~isempty(mcp) && isvalid(mcp)
    mcp.stop();
end

% 事件回调函数
function onEvent(data)
    switch data.type
        case 'thinking'
            if isfield(data, 'message')
                fprintf('[UI] %s\n', data.message);
            else
                fprintf('[UI] Agent 思考中...\n');
            end
        case 'toolCall'
            fprintf('[TOOL CALL] %s\n', data.toolName);
        case 'toolResult'
            status = 'OK';
            if data.isError, status = 'ERROR'; end
            content = data.result;
            if numel(content) > 100
                content = [content(1:100), '...'];
            end
            fprintf('[TOOL RESULT] %s [%s]: %s\n', data.toolName, status, content);
        case 'statusUpdate'
            if isfield(data, 'message')
                fprintf('[STATUS] %s\n', data.message);
            end
        case 'error'
            fprintf('[ERROR] %s\n', data.message);
        otherwise
            % 忽略其他事件
    end
end