% =============================================================================
% 文件: test_ClaudeClient.m
% 版本: 2026-04-15
% 功能说明:
%   ClaudeClient 类的单元测试
%   验证 API 客户端的构造、公共方法等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_ClaudeClient
%   或使用 MATLAB 测试运行器: runtests test_ClaudeClient.m
%
% 注意:
%   部分测试需要有效的 API Key 才能执行真实 API 调用
% =============================================================================

classdef test_ClaudeClient < matlab.unittest.TestCase

    properties
        TestAPIKey
        TestBaseURL
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 获取测试配置
            s = mbdc.SettingsManager.getAll();
            testCase.TestAPIKey = s.APIKey;
            testCase.TestBaseURL = s.BaseURL;
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (Test)

        %% === 构造函数测试 ===

        function test_constructor_default(testCase)
            % 测试默认构造函数
            client = mbdc.ClaudeClient();

            % 属性类型检查
            testCase.verifyInstanceOf(client.BaseURL, 'string');
            testCase.verifyInstanceOf(client.APIKey, 'string');
            testCase.verifyInstanceOf(client.Model, 'string');
            testCase.verifyInstanceOf(client.MaxTokens, 'int32');
            % 空字符串检查
            testCase.verifyTrue(strlength(client.APIKey) == 0);
        end

        function test_constructor_withAPIKey(testCase)
            % 测试带 API Key 的构造函数
            client = mbdc.ClaudeClient('sk-test-key');

            testCase.verifyEqual(char(client.APIKey), 'sk-test-key');
        end

        function test_constructor_withOptions(testCase)
            % 测试带选项的构造函数
            client = mbdc.ClaudeClient('sk-test-key', ...
                'BaseURL', 'https://custom.api.com', ...
                'Model', 'claude-haiku-4-5', ...
                'MaxTokens', 4096);

            testCase.verifyEqual(char(client.APIKey), 'sk-test-key');
            testCase.verifyEqual(char(client.BaseURL), 'https://custom.api.com');
            testCase.verifyEqual(char(client.Model), 'claude-haiku-4-5');
            testCase.verifyEqual(client.MaxTokens, int32(4096));
        end

        %% === 公共方法测试 ===

        function test_sendMessageWithTools_structure(testCase)
            % 测试 sendMessageWithTools 返回结构
            if isempty(testCase.TestAPIKey)
                testCase.skipTest('API Key not configured');
            end

            client = mbdc.ClaudeClient(testCase.TestAPIKey, ...
                'BaseURL', testCase.TestBaseURL);

            tools = mbdc.ToolRegistry.getClaudeToolDefinitions();

            % 这会发送真实请求，可能需要网络
            try
                resp = client.sendMessageWithTools('Say hello in one word', tools);

                testCase.verifyTrue(isfield(resp, 'text'));
                testCase.verifyTrue(isfield(resp, 'toolCalls'));
                testCase.verifyTrue(isfield(resp, 'stopReason'));
            catch ME
                if contains(ME.message, 'API') || contains(ME.message, 'network')
                    testCase.skipTest(sprintf('API call failed: %s', ME.message));
                else
                    rethrow(ME);
                end
            end
        end

        function test_testConnection(testCase)
            % 测试连接检测方法
            if isempty(testCase.TestAPIKey)
                testCase.skipTest('API Key not configured');
            end

            client = mbdc.ClaudeClient(testCase.TestAPIKey, ...
                'BaseURL', testCase.TestBaseURL);

            try
                ok = client.testConnection();
                testCase.verifyTrue(ok);
            catch ME
                if contains(ME.message, 'API') || contains(ME.message, 'network')
                    testCase.skipTest(sprintf('API call failed: %s', ME.message));
                else
                    rethrow(ME);
                end
            end
        end

        function test_parseToolResponsePublic(testCase)
            % 测试 parseToolResponsePublic 公共包装器
            client = mbdc.ClaudeClient('sk-test');

            % 构造一个模拟的 API 响应
            apiResp = struct(...
                'stopReason', 'end_turn', ...
                'contentBlocks', {{
                    struct('type', 'text', 'text', 'Test response')
                }} ...
            );

            resp = client.parseToolResponsePublic(apiResp);
            testCase.verifyEqual(resp.text, 'Test response');
            testCase.verifyEqual(resp.stopReason, 'end_turn');
        end

        %% === 工具响应解析测试 ===

        function test_parseToolResponse_withText(testCase)
            % 测试带文本的工具响应解析
            client = mbdc.ClaudeClient('sk-test');

            apiResp = struct(...
                'stopReason', 'end_turn', ...
                'contentBlocks', {{
                    struct('type', 'text', 'text', 'The answer is 42.')
                }} ...
            );

            resp = client.parseToolResponsePublic(apiResp);

            testCase.verifyEqual(resp.text, 'The answer is 42.');
            testCase.verifyEmpty(resp.toolCalls);
            testCase.verifyEqual(resp.stopReason, 'end_turn');
        end

        function test_parseToolResponse_withToolCalls(testCase)
            % 测试带工具调用的响应解析
            client = mbdc.ClaudeClient('sk-test');

            apiResp = struct(...
                'stopReason', 'tool_use', ...
                'contentBlocks', {{
                    struct('type', 'tool_use', 'name', 'evaluate_matlab_code', ...
                           'input', struct('code', 'disp(1)'))
                }} ...
            );

            resp = client.parseToolResponsePublic(apiResp);

            testCase.verifyEmpty(resp.text);
            testCase.verifyEqual(numel(resp.toolCalls), 1);
            testCase.verifyEqual(resp.toolCalls{1}{1}, 'evaluate_matlab_code');
        end

        function test_parseToolResponse_mixed(testCase)
            % 测试混合响应（文本+工具调用）
            client = mbdc.ClaudeClient('sk-test');

            apiResp = struct(...
                'stopReason', 'tool_use', ...
                'contentBlocks', {{
                    struct('type', 'text', 'text', 'Let me calculate that.')
                    struct('type', 'tool_use', 'name', 'evaluate_matlab_code', ...
                           'input', struct('code', '2+2'))
                }} ...
            );

            resp = client.parseToolResponsePublic(apiResp);

            testCase.verifyFalse(isempty(resp.text));
            testCase.verifyEqual(numel(resp.toolCalls), 1);
        end

        function test_parseToolResponse_emptyBlocks(testCase)
            % 测试空内容块
            client = mbdc.ClaudeClient('sk-test');

            apiResp = struct(...
                'stopReason', 'end_turn', ...
                'contentBlocks', {{}} ...
            );

            resp = client.parseToolResponsePublic(apiResp);
            testCase.verifyEmpty(resp.text);
            testCase.verifyEmpty(resp.toolCalls);
        end

        function test_parseToolResponse_unknownBlockType(testCase)
            % 测试未知块类型（应被忽略）
            client = mbdc.ClaudeClient('sk-test');

            apiResp = struct(...
                'stopReason', 'end_turn', ...
                'contentBlocks', {{
                    struct('type', 'unknown_type', 'data', 'test')
                    struct('type', 'text', 'text', 'Hello')
                }} ...
            );

            resp = client.parseToolResponsePublic(apiResp);
            testCase.verifyEqual(resp.text, 'Hello');
        end

        %% === 边界情况测试 ===

        function test_sendMessageWithTools_noTools(testCase)
            % 测试不带工具的请求
            if isempty(testCase.TestAPIKey)
                testCase.skipTest('API Key not configured');
            end

            client = mbdc.ClaudeClient(testCase.TestAPIKey, ...
                'BaseURL', testCase.TestBaseURL);

            try
                resp = client.sendMessageWithTools('Hello', {});
                testCase.verifyTrue(isfield(resp, 'text'));
            catch ME
                if contains(ME.message, 'API') || contains(ME.message, 'network')
                    testCase.skipTest(sprintf('API call failed: %s', ME.message));
                else
                    rethrow(ME);
                end
            end
        end

    end

end