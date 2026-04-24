% =============================================================================
% 文件: test_sendMessageWithTools.m
% 版本: 2026-04-13
% 路径: test_sendMessageWithTools.m
% -----------------------------------------------------------------------------
% 功能说明:
%   真实测试 sendMessageWithTools 方法，展示完整 API 响应日志
%
% 使用方法:
%   在 MATLAB 命令窗口运行此脚本
% =============================================================================

fprintf('=== sendMessageWithTools 完整日志测试 ===\n\n');

% 1. 获取 Settings
fprintf('1. 获取配置...\n');
s = mbdc.SettingsManager.getAll();
fprintf('   API Key: %s***\n', s.APIKey(1:min(10,end)));
fprintf('   BaseURL: %s\n', s.BaseURL);
fprintf('   Model: %s\n', s.Model);
fprintf('\n');

% 2. 创建 ClaudeClient
fprintf('2. 创建 ClaudeClient...\n');
client = mbdc.ClaudeClient(s.APIKey, ...
    'BaseURL',   s.BaseURL, ...
    'Model',     s.Model, ...
    'MaxTokens', s.MaxTokens);
fprintf('\n');

% 3. 获取工具定义
fprintf('3. 获取工具定义 (7个工具)...\n');
tools = mbdc.ToolRegistry.getClaudeToolDefinitions();
fprintf('\n');

% 4. 构造请求体并显示
fprintf('4. API 请求体 (JSON):\n');
bodyStruct = struct();
bodyStruct.model = s.Model;
bodyStruct.max_tokens = s.MaxTokens;
bodyStruct.messages = {struct('role', 'user', 'content', '帮我创建一个名为 TestModel 的模型')};
bodyStruct.tools = tools;
bodyStruct.tool_choice = struct('type', 'auto');
fprintf('%s\n', jsonencode(bodyStruct));
fprintf('\n');

% 5. 发送请求并获取原始响应
fprintf('5. 发送真实请求...\n');
fprintf('   用户输入: "帮我创建一个名为 TestModel 的模型"\n');
fprintf('   等待 Claude 响应...\n\n');

% 手动构造消息并发送，获取原始响应
messages{1} = struct('role', 'user', 'content', '帮我创建一个名为 TestModel 的模型');
rawResp = client.sendMessage(messages, '', tools);

fprintf('6. RAW API 响应 (原始内容):\n');
fprintf('   stop_reason: %s\n', rawResp.stopReason);
fprintf('   content blocks 数量: %d\n', numel(rawResp.contentBlocks));
fprintf('\n');

for i = 1:numel(rawResp.contentBlocks)
    block = rawResp.contentBlocks{i};
    fprintf('   Block[%d]:\n', i);
    fprintf('     type: %s\n', block.type);
    if isfield(block, 'text')
        fprintf('     text: %s\n', block.text);
    end
    if isfield(block, 'name')
        fprintf('     name: %s\n', block.name);
    end
    if isfield(block, 'input')
        fprintf('     input: %s\n', jsonencode(block.input));
    end
    fprintf('\n');
end

% 7. 解析后的结果
fprintf('7. parseToolResponse 解析结果:\n');
parsed = client.parseToolResponse(rawResp);
fprintf('   text: "%s"\n', parsed.text);
fprintf('   stopReason: %s\n', parsed.stopReason);
fprintf('   toolCalls 数量: %d\n', numel(parsed.toolCalls));

for i = 1:numel(parsed.toolCalls)
    toolCall = parsed.toolCalls{i};
    fprintf('\n   ToolCall[%d]:\n', i);
    fprintf('     {toolName, args}\n');
    fprintf('     toolName: %s\n', toolCall{1});
    fprintf('     args: %s\n', jsonencode(toolCall{2}));
end

fprintf('\n=== 测试完成 ===\n');