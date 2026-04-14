% =============================================================================
% 文件: test_runReAct.m
% 版本: 2026-04-15
% 功能说明:
%   测试 AgentLoop.runReAct 方法
%   验证 ReAct 循环的 Think-Act-Observe 闭环
%
% 使用方法:
%   在 MATLAB 命令窗口运行此脚本
% =============================================================================

%% 初始化
fprintf('=== 测试 AgentLoop.runReAct ===\n\n');

%% 1. 获取配置
fprintf('1. 获取配置...\n');
s = mbdc.SettingsManager.getAll();
if isempty(s.APIKey)
    error('API Key 未配置，请在 MBDCopilot Settings 中配置');
end
fprintf('   API Key: %s***\n', s.APIKey(1:min(10,end)));
fprintf('   BaseURL: %s\n', s.BaseURL);
fprintf('   Model: %s\n', s.Model);
fprintf('\n');

%% 2. 创建 ClaudeClient
fprintf('2. 创建 ClaudeClient...\n');
claude = mbdc.ClaudeClient(s.APIKey, ...
    'BaseURL',   s.BaseURL, ...
    'Model',     s.Model, ...
    'MaxTokens', s.MaxTokens);
fprintf('   创建成功\n\n');

%% 3. 创建 MCPBridge（如果配置了）
fprintf('3. 创建 MCPBridge...\n');
mcp = [];
if ~isempty(s.MCPBinaryPath) && isfile(s.MCPBinaryPath)
    try
        mcp = mbdc.MCPBridge(s.MCPBinaryPath, ...
            'MATLABRoot',  s.MATLABRoot, ...
            'DisplayMode', s.DisplayMode);
        mcp.start();
        fprintf('   MCP 启动成功\n\n');
    catch ME
        fprintf('   MCP 启动失败: %s\n', ME.message);
        fprintf('   将跳过需要 MCP 的工具\n\n');
    end
else
    fprintf('   MCP 未配置\n\n');
end

%% 4. 创建 Session 和 AgentLoop
fprintf('4. 创建 AgentLoop...\n');
session = mbdc.ConversationSession();
agent = mbdc.AgentLoop(claude, mcp, session);

% 设置事件回调
agent.OnEvent = @onEvent;
fprintf('   创建成功\n\n');

%% 5. 执行测试任务
userQuery = 'What is 2 + 2? Just answer the math question.';
fprintf('5. 执行测试任务...\n');
fprintf('   Task: "%s"\n', userQuery);
fprintf('   等待 Agent 回复...\n\n');

stepCount = 0;
toolCallCount = 0;

function onEvent(data)
    persistent localStepCount;
    persistent localToolCallCount;
    if isempty(localStepCount)
        localStepCount = 0;
        localToolCallCount = 0;
    end

    switch data.type
        case 'thinking'
            msg = 'Agent is thinking...';
            if isfield(data, 'message')
                msg = data.message;
            end
            fprintf('[THINKING] %s\n', msg);
        case 'toolCall'
            localToolCallCount = localToolCallCount + 1;
            fprintf('[TOOL CALL #%d] %s\n', localToolCallCount, data.toolName);
            if isfield(data, 'toolInput')
                fprintf('    参数: %s\n', jsonencode(data.toolInput));
            end
        case 'toolResult'
            status = 'OK';
            if data.isError, status = 'ERROR'; end
            content = data.result;
            if numel(content) > 200
                content = [content(1:200), '...'];
            end
            fprintf('[TOOL RESULT] %s [%s]: %s\n', data.toolName, status, content);
        case 'statusUpdate'
            if isfield(data, 'message')
                fprintf('[STATUS] %s\n', data.message);
            end
        case 'error'
            fprintf('[ERROR] %s\n', data.message);
        case 'done'
            fprintf('[DONE] Agent 循环结束\n');
    end
end

tic;
try
    result = agent.runReAct(userQuery);
    elapsed = toc;
catch ME
    elapsed = toc;
    fprintf('   执行异常: %s\n', ME.message);
    result = [];
end

fprintf('\n');

%% 6. 显示结果
if ~isempty(result)
    fprintf('=== 执行结果 ===\n');
    fprintf('总步数: %d/%d\n', result.totalSteps, 8);
    fprintf('是否完成: %s\n', mat2str(result.isComplete));
    fprintf('耗时: %.1f 秒\n', elapsed);
    fprintf('\n');

    if ~isempty(result.finalText)
        fprintf('最终文本:\n%s\n', result.finalText);
    else
        fprintf('最终文本: (空)\n');
    end

    fprintf('\n=== History 记录 ===\n');
    for i = 1:numel(result.history)
        h = result.history{i};
        fprintf('\n--- Step %d ---\n', i);

        % Thought
        thoughtStr = '';
        if isfield(h, 'thought')
            if ischar(h.thought)
                thoughtStr = strtrim(h.thought);
            elseif iscell(h.thought) && ~isempty(h.thought)
                thoughtStr = strtrim(h.thought{1});
            end
        end
        if ~isempty(thoughtStr)
            if numel(thoughtStr) > 150
                thoughtStr = [thoughtStr(1:150), '...'];
            end
            fprintf('Thought: %s\n', thoughtStr);
        end

        % Action
        if isfield(h, 'action')
            if iscell(h.action)
                for aIdx = 1:numel(h.action)
                    action = h.action{aIdx};
                    if iscell(action) && numel(action) >= 1
                        fprintf('Action: %s\n', action{1});
                    end
                end
            elseif isstruct(h.action)
                fprintf('Action: %s\n', h.action.toolName);
            end
        end

        % Observation
        obsStr = '';
        if isfield(h, 'observation')
            if ischar(h.observation)
                obsStr = strtrim(h.observation);
            elseif iscell(h.observation) && ~isempty(h.observation)
                obsStr = strtrim(h.observation{1});
            end
        end
        if ~isempty(obsStr)
            if numel(obsStr) > 200
                obsStr = [obsStr(1:200), '...'];
            end
            fprintf('Observation: %s\n', obsStr);
        end
    end
else
    fprintf('执行失败或无结果\n');
end

%% 7. 清理
fprintf('\n=== 测试完成 ===\n');
if ~isempty(mcp) && isvalid(mcp)
    mcp.stop();
end