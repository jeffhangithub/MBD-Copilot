% =============================================================================
% 文件: test_ConversationSession.m
% 版本: 2026-04-15
% 功能说明:
%   ConversationSession 类的单元测试
%   验证消息管理、会话持久化等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_ConversationSession
%   或使用 MATLAB 测试运行器: runtests test_ConversationSession.m
% =============================================================================

classdef test_ConversationSession < matlab.unittest.TestCase

    properties
        TestSession
        TempDir
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 创建临时目录用于测试
            testCase.TempDir = fullfile(tempdir, 'MBDCopilot_Test', datestr(now, 'yyyymmdd_HHMMSS'));
            mkdir(testCase.TempDir);
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 清理临时目录
            try
                rmdir(testCase.TempDir, 's');
            catch
            end
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (TestMethodSetup)
        function setupMethod(testCase)
            % 每个测试前创建新会话
            testCase.TestSession = mbdc.ConversationSession();
        end
    end

    methods (Test)

        %% === 构造函数测试 ===

        function test_constructor_default(testCase)
            % 测试默认构造函数
            session = mbdc.ConversationSession();
            testCase.verifyNotEmpty(session.SessionId);
            testCase.verifyInstanceOf(session.SessionId, 'string');
            testCase.verifyTrue(startsWith(session.SessionId, 'sess_'));
            testCase.verifyEqual(session.messageCount, 0);
            % SystemPrompt 默认为空字符串
            testCase.verifyTrue(isempty(session.SystemPrompt) || strcmp(session.SystemPrompt, ''));
        end

        function test_constructor_withSystemPrompt(testCase)
            % 测试带系统提示的构造函数
            prompt = 'You are a helpful assistant.';
            session = mbdc.ConversationSession(prompt);
            % SystemPrompt 存储为 string 类型
            testCase.verifyEqual(char(session.SystemPrompt), prompt);
        end

        %% === 消息添加测试 ===

        function test_addUserMessage(testCase)
            % 测试添加用户消息
            testCase.TestSession.addUserMessage('Hello, world!');
            testCase.verifyEqual(testCase.TestSession.messageCount, 1);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.role, 'user');
            testCase.verifyEqual(msgs{1}.content, 'Hello, world!');
        end

        function test_addUserMessage_multiple(testCase)
            % 测试添加多条用户消息
            testCase.TestSession.addUserMessage('First message');
            testCase.TestSession.addUserMessage('Second message');
            testCase.TestSession.addUserMessage('Third message');

            testCase.verifyEqual(testCase.TestSession.messageCount, 3);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.content, 'First message');
            testCase.verifyEqual(msgs{2}.content, 'Second message');
            testCase.verifyEqual(msgs{3}.content, 'Third message');
        end

        function test_addAssistantText(testCase)
            % 测试添加助手文本消息
            testCase.TestSession.addAssistantText('I am here to help.');
            testCase.verifyEqual(testCase.TestSession.messageCount, 1);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.role, 'assistant');
            testCase.verifyEqual(msgs{1}.content, 'I am here to help.');
        end

        function test_addAssistantContent_withTextBlock(testCase)
            % 测试添加带内容块的助手消息
            contentBlocks = {
                struct('type', 'text', 'text', 'Here is the result.')
            };
            testCase.TestSession.addAssistantContent(contentBlocks);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.role, 'assistant');
            testCase.verifyEqual(msgs{1}.content{1}.type, 'text');
            testCase.verifyEqual(msgs{1}.content{1}.text, 'Here is the result.');
        end

        function test_addAssistantContent_withToolUseBlock(testCase)
            % 测试添加带工具调用的助手消息
            contentBlocks = {
                struct('type', 'tool_use', 'id', 'toolu_1', 'name', 'evaluate_matlab_code', ...
                       'input', struct('code', 'disp(1)'))
            };
            testCase.TestSession.addAssistantContent(contentBlocks);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.role, 'assistant');
            testCase.verifyEqual(msgs{1}.content{1}.type, 'tool_use');
            testCase.verifyEqual(msgs{1}.content{1}.name, 'evaluate_matlab_code');
        end

        function test_addToolResult(testCase)
            % 测试添加工具结果
            testCase.TestSession.addToolResult('toolu_1', 'Result: 42', false);
            testCase.verifyEqual(testCase.TestSession.messageCount, 1);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.role, 'user');
            testCase.verifyEqual(msgs{1}.content{1}.type, 'tool_result');
            testCase.verifyEqual(msgs{1}.content{1}.tool_use_id, 'toolu_1');
            testCase.verifyEqual(msgs{1}.content{1}.content, 'Result: 42');
        end

        function test_addToolResult_withError(testCase)
            % 测试添加错误工具结果
            testCase.TestSession.addToolResult('toolu_2', 'Error occurred', true);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyTrue(msgs{1}.content{1}.is_error);
        end

        %% === 对话流程测试 ===

        function test_fullConversationFlow(testCase)
            % 测试完整对话流程
            % 1. 用户提问
            testCase.TestSession.addUserMessage('What is 2+2?');

            % 2. 助手回复（文本+工具调用）
            assistantContent = {
                struct('type', 'text', 'text', 'Let me calculate that.')
                struct('type', 'tool_use', 'id', 'toolu_1', 'name', 'evaluate_matlab_code', ...
                       'input', struct('code', '2+2'))
            };
            testCase.TestSession.addAssistantContent(assistantContent);

            % 3. 工具结果
            testCase.TestSession.addToolResult('toolu_1', 'ans = 4', false);

            % 4. 助手最终回复
            testCase.TestSession.addAssistantText('The answer is 4.');

            testCase.verifyEqual(testCase.TestSession.messageCount, 4);
        end

        %% === 清空会话测试 ===

        function test_clear(testCase)
            % 测试清空会话
            testCase.TestSession.addUserMessage('Test');
            testCase.TestSession.addAssistantText('Response');
            testCase.verifyEqual(testCase.TestSession.messageCount, 2);

            testCase.TestSession.clear();
            testCase.verifyEqual(testCase.TestSession.messageCount, 0);

            % SessionId 应该被重新生成
            testCase.verifyNotEmpty(testCase.TestSession.SessionId);
            testCase.verifyTrue(startsWith(testCase.TestSession.SessionId, 'sess_'));
        end

        %% === 持久化测试 ===

        function test_saveAndLoad(testCase)
            % 测试保存和加载会话
            % 准备会话数据
            testCase.TestSession.SystemPrompt = 'Test prompt';
            testCase.TestSession.addUserMessage('User message');
            testCase.TestSession.addAssistantText('Assistant response');
            testCase.TestSession.addToolResult('toolu_1', 'Tool result', false);

            originalSessionId = testCase.TestSession.SessionId;

            % 保存到文件
            filepath = fullfile(testCase.TempDir, 'test_session.json');
            testCase.TestSession.save(filepath);
            testCase.verifyTrue(isfile(filepath));

            % 加载到新会话
            loadedSession = mbdc.ConversationSession();
            loadedSession.load(filepath);

            % 验证加载的数据
            testCase.verifyEqual(loadedSession.SessionId, originalSessionId);
            % SystemPrompt 存储为 string 类型
            testCase.verifyEqual(char(loadedSession.SystemPrompt), 'Test prompt');
            testCase.verifyEqual(loadedSession.messageCount, 3);
        end

        function test_load_nonexistentFile(testCase)
            % 测试加载不存在的文件
            session = mbdc.ConversationSession();
            % fileread 抛出 'MATLAB:fileread:cannotOpenFile' 错误
            testCase.verifyError(@() session.load('nonexistent_file.json'), ...
                'MATLAB:fileread:cannotOpenFile');
        end

        %% === 边界情况测试 ===

        function test_emptyMessage(testCase)
            % 测试空消息
            testCase.TestSession.addUserMessage('');
            testCase.verifyEqual(testCase.TestSession.messageCount, 1);
        end

        function test_unicodeMessage(testCase)
            % 测试 Unicode 消息
            unicodeText = '你好，世界！🎉';
            testCase.TestSession.addUserMessage(unicodeText);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.content, unicodeText);
        end

        function test_multilineMessage(testCase)
            % 测试多行消息
            multilineText = sprintf('Line 1\nLine 2\nLine 3');
            testCase.TestSession.addUserMessage(multilineText);

            msgs = testCase.TestSession.getMessages();
            testCase.verifyEqual(msgs{1}.content, multilineText);
        end

        function test_messageCount_accuracy(testCase)
            % 测试 messageCount 准确性
            testCase.verifyEqual(testCase.TestSession.messageCount, 0);

            testCase.TestSession.addUserMessage('Msg 1');
            testCase.verifyEqual(testCase.TestSession.messageCount, 1);

            testCase.TestSession.addAssistantText('Msg 2');
            testCase.verifyEqual(testCase.TestSession.messageCount, 2);

            testCase.TestSession.addToolResult('toolu_1', 'Msg 3', false);
            testCase.verifyEqual(testCase.TestSession.messageCount, 3);

            testCase.TestSession.clear();
            testCase.verifyEqual(testCase.TestSession.messageCount, 0);
        end

    end

end