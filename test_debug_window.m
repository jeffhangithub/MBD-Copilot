% =============================================================================
% 文件: test_debug_window.m
% 功能: 诊断调试窗口问题
% =============================================================================

%% 1. 创建 MBDCopilot
fprintf('=== 诊断调试窗口 ===\n\n');

app = MBDCopilot();
pause(3);

%% 2. 检查 Session.SystemPrompt
fprintf('1. 检查 Session.SystemPrompt:\n');
if isempty(app.Session)
    fprintf('   Session: EMPTY\n');
elseif isempty(app.Session.SystemPrompt)
    fprintf('   SystemPrompt: EMPTY\n');
else
    fprintf('   SystemPrompt (前200字符):\n   %s\n', app.Session.SystemPrompt(1:min(200,end)));
end

%% 3. 检查 AgentLoop.OnEvent
fprintf('\n2. 检查 AgentLoop.OnEvent:\n');
if isempty(app.AgentLoop_)
    fprintf('   AgentLoop: EMPTY\n');
else
    fprintf('   OnEvent type: %s\n', class(app.AgentLoop_.OnEvent));
    fprintf('   OnEvent: %s\n', func2str(app.AgentLoop_.OnEvent));
end

%% 4. 打开调试窗口
fprintf('\n3. 打开调试窗口...\n');
app.toggleDebugWindow();
pause(1);

fprintf('\n4. 检查调试窗口:\n');
if isvalid(app.DebugFigure)
    fprintf('   DebugFigure: VALID\n');
else
    fprintf('   DebugFigure: INVALID\n');
end
if isvalid(app.DebugTextArea)
    fprintf('   DebugTextArea: VALID\n');
    content = app.DebugTextArea.Value;
    if iscell(content)
        fprintf('   Content lines: %d\n', length(content));
    end
else
    fprintf('   DebugTextArea: INVALID\n');
end

%% 5. 手动触发一个事件，测试事件链
fprintf('\n5. 手动触发测试事件...\n');
testEvent = struct('type', 'thinking', 'message', 'Test message from诊断');
fprintf('   发送测试事件: thinking - %s\n', testEvent.message);

% 直接调用 onDebugEvent
app.onDebugEvent(testEvent);
pause(0.5);

% 检查调试窗口内容
if isvalid(app.DebugTextArea)
    content = app.DebugTextArea.Value;
    if iscell(content) && length(content) > 1
        fprintf('   调试窗口最后一行: %s\n', content{end});
    end
end

%% 6. 检查完整的 onAgentEvent 链
fprintf('\n6. 测试完整事件链 (通过 onAgentEvent)...\n');
testEvent2 = struct('type', 'thinking', 'message', 'Through onAgentEvent');
app.onAgentEvent(testEvent2);
pause(0.5);

if isvalid(app.DebugTextArea)
    content = app.DebugTextArea.Value;
    if iscell(content)
        fprintf('   调试窗口行数: %d\n', length(content));
        for i = max(1,length(content)-3):length(content)
            fprintf('   [%d]: %s\n', i, content{i}(1:min(100,length(content{i}))));
        end
    end
end

fprintf('\n=== 诊断完成 ===\n');
fprintf('如果调试窗口没有记录事件，说明事件链有问题。\n');