% =============================================================================
% 文件: test_SessionManager.m
% 版本: 2026-04-15
% 功能说明:
%   SessionManager 类的单元测试
%   验证会话管理、持久化等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_SessionManager
%   或使用 MATLAB 测试运行器: runtests test_SessionManager.m
% =============================================================================

classdef test_SessionManager < matlab.unittest.TestCase

    properties
        TestSessionMgr
        TestSessions
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 创建测试会话管理器
            testCase.TestSessionMgr = mbdc.SessionManager();
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 清理测试会话
            try
                testCase.TestSessionMgr.clearAllSessions();
            catch
                % 忽略清理失败
            end
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (TestMethodSetup)
        function setupMethod(testCase)
            % 每个测试前清空所有会话
            try
                testCase.TestSessionMgr.clearAllSessions();
            catch
            end
            testCase.TestSessions = {};
        end
    end

    methods (Test)

        %% === 构造函数测试 ===

        function test_constructor(testCase)
            % 测试构造函数
            mgr = mbdc.SessionManager();
            testCase.verifyInstanceOf(mgr, 'mbdc.SessionManager');
        end

        function test_constructor_createsDirectory(testCase)
            % 测试会话目录创建
            mgr = mbdc.SessionManager();
            % 目录应该已经存在
            dirPath = fullfile(prefdir, 'MBDCopilot', 'sessions');
            testCase.verifyTrue(isfolder(dirPath));
        end

        %% === 保存会话测试 ===

        function test_saveSession(testCase)
            % 测试保存会话
            session = mbdc.ConversationSession();
            session.addUserMessage('Test message');

            testCase.TestSessionMgr.saveSession(session);

            % 验证文件已创建
            files = dir(fullfile(prefdir, 'MBDCopilot', 'sessions', 'session_*.json'));
            testCase.verifyEqual(numel(files), 1);
        end

        function test_saveSession_multiple(testCase)
            % 测试保存多个会话
            for i = 1:3
                session = mbdc.ConversationSession();
                session.addUserMessage(sprintf('Message %d', i));
                testCase.TestSessionMgr.saveSession(session);
            end

            files = dir(fullfile(prefdir, 'MBDCopilot', 'sessions', 'session_*.json'));
            testCase.verifyEqual(numel(files), 3);
        end

        function test_saveSession_invalid(testCase)
            % 测试保存无效会话
            testCase.verifyError(@() testCase.TestSessionMgr.saveSession([]), ...
                'SessionManager:InvalidSession');
        end

        %% === 加载会话测试 ===

        function test_loadSession(testCase)
            % 测试加载会话
            % 创建并保存会话
            originalSession = mbdc.ConversationSession();
            originalSession.SystemPrompt = 'Test prompt';
            originalSession.addUserMessage('Hello');
            originalSession.addAssistantText('Hi there');

            testCase.TestSessionMgr.saveSession(originalSession);
            originalId = originalSession.SessionId;

            % 加载会话
            loadedSession = testCase.TestSessionMgr.loadSession(originalId);

            % 验证
            testCase.verifyEqual(loadedSession.SessionId, originalId);
            testCase.verifyEqual(char(loadedSession.SystemPrompt), 'Test prompt');
            testCase.verifyEqual(loadedSession.messageCount, 2);
        end

        function test_loadSession_nonexistent(testCase)
            % 测试加载不存在的会话
            testCase.verifyError(@() testCase.TestSessionMgr.loadSession('nonexistent_id'), ...
                'SessionManager:SessionNotFound');
        end

        %% === 列出会话测试 ===

        function test_listSessions_empty(testCase)
            % 测试列出空会话列表
            sessions = testCase.TestSessionMgr.listSessions();
            testCase.verifyInstanceOf(sessions, 'struct');
            testCase.verifyEqual(numel(sessions), 0);
        end

        function test_listSessions_withSessions(testCase)
            % 测试列出多个会话
            % 创建三个会话
            for i = 1:3
                session = mbdc.ConversationSession();
                session.addUserMessage(sprintf('Message %d', i));
                testCase.TestSessionMgr.saveSession(session);
            end

            sessions = testCase.TestSessionMgr.listSessions();

            testCase.verifyEqual(numel(sessions), 3);
            testCase.verifyTrue(all([sessions.messageCount] >= 1));
        end

        function test_listSessions_sorted(testCase)
            % 测试会话按修改时间排序
            % 创建三个会话
            for i = 1:3
                session = mbdc.ConversationSession();
                session.addUserMessage(sprintf('Message %d', i));
                pause(0.1);  % 确保时间戳不同
                testCase.TestSessionMgr.saveSession(session);
            end

            sessions = testCase.TestSessionMgr.listSessions();

            % 验证排序（最新在前）
            for i = 1:numel(sessions)-1
                testCase.verifyTrue(sessions(i).lastModified >= sessions(i+1).lastModified);
            end
        end

        function test_listSessions_fields(testCase)
            % 测试会话列表包含必需字段
            session = mbdc.ConversationSession();
            session.addUserMessage('Test');
            testCase.TestSessionMgr.saveSession(session);

            sessions = testCase.TestSessionMgr.listSessions();

            requiredFields = {'sessionId', 'createdAt', 'messageCount', 'filepath', 'lastModified'};
            for i = 1:numel(requiredFields)
                testCase.verifyTrue(isfield(sessions, requiredFields{i}), ...
                    sprintf('Missing field: %s', requiredFields{i}));
            end
        end

        %% === 删除会话测试 ===

        function test_deleteSession(testCase)
            % 测试删除会话
            session = mbdc.ConversationSession();
            session.addUserMessage('To be deleted');
            testCase.TestSessionMgr.saveSession(session);
            sessionId = session.SessionId;

            % 验证会话已保存
            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 1);

            % 删除会话
            testCase.TestSessionMgr.deleteSession(sessionId);

            % 验证已删除
            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 0);
        end

        function test_deleteSession_nonexistent(testCase)
            % 测试删除不存在的会话（不应抛出错误）
            % 应该静默失败
            try
                testCase.TestSessionMgr.deleteSession('nonexistent_id');
                result = true;
            catch
                result = false;
            end
            testCase.verifyTrue(result);
        end

        %% === 会话计数测试 ===

        function test_getSessionCount_empty(testCase)
            % 测试获取空会话计数
            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 0);
        end

        function test_getSessionCount_multiple(testCase)
            % 测试获取多个会话计数
            for i = 1:5
                session = mbdc.ConversationSession();
                session.addUserMessage(sprintf('Message %d', i));
                testCase.TestSessionMgr.saveSession(session);
            end

            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 5);
        end

        %% === 清空所有会话测试 ===

        function test_clearAllSessions(testCase)
            % 测试清空所有会话
            % 创建多个会话
            for i = 1:3
                session = mbdc.ConversationSession();
                session.addUserMessage(sprintf('Message %d', i));
                testCase.TestSessionMgr.saveSession(session);
            end

            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 3);

            % 清空
            testCase.TestSessionMgr.clearAllSessions();

            testCase.verifyEqual(testCase.TestSessionMgr.getSessionCount(), 0);
        end

        %% === 边界情况测试 ===

        function test_saveAndLoad_unicodeContent(testCase)
            % 测试保存和加载包含 Unicode 的会话
            session = mbdc.ConversationSession();
            session.addUserMessage('你好，世界！🎉');
            session.addAssistantText('Hello, world! 🌍');

            testCase.TestSessionMgr.saveSession(session);

            loaded = testCase.TestSessionMgr.loadSession(session.SessionId);
            testCase.verifyEqual(loaded.messageCount, 2);
        end

        function test_saveAndLoad_longContent(testCase)
            % 测试保存和加载长内容会话
            session = mbdc.ConversationSession();
            longText = repmat('A', 1, 10000);
            session.addUserMessage(longText);

            testCase.TestSessionMgr.saveSession(session);

            loaded = testCase.TestSessionMgr.loadSession(session.SessionId);
            testCase.verifyEqual(loaded.messageCount, 1);
            testCase.verifyEqual(loaded.getMessages{1}.content, longText);
        end

        function test_sessionIdUniqueness(testCase)
            % 测试会话 ID 唯一性
            session1 = mbdc.ConversationSession();
            session2 = mbdc.ConversationSession();

            testCase.verifyFalse(isequal(session1.SessionId, session2.SessionId));
        end

    end

end