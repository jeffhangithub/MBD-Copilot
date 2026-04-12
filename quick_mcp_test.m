function quick_mcp_test()
% quick_mcp_test  快速测试 MCP 服务器启动和通信
%
% =============================================================================
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   简化的 MCP 服务器快速测试脚本。显示 MCP 服务器的所有输出，
%   帮助诊断初始化问题。
%
% 被主程序调用:
%   否 - 独立诊断脚本，由用户手动运行
%
% 死代码:
%   否 - 所有代码均可能被执行
% =============================================================================

fprintf('=== 快速 MCP 测试 ===\n\n');

% 获取配置
s = mbdc.SettingsManager.getAll();

if isempty(s.MCPBinaryPath) || ~isfile(s.MCPBinaryPath)
    fprintf('错误: MCP 二进制文件未配置或不存在\n');
    fprintf('路径: %s\n', s.MCPBinaryPath);
    return;
end

fprintf('MCP 二进制: %s\n', s.MCPBinaryPath);
fprintf('MATLAB Root: %s\n', s.MATLABRoot);
fprintf('Display Mode: %s\n\n', s.DisplayMode);

% 构建命令
args = {};
if ~isempty(s.MATLABRoot)
    args{end+1} = sprintf('--matlab-root=%s', s.MATLABRoot);
end
args{end+1} = sprintf('--matlab-display-mode=%s', s.DisplayMode);
args{end+1} = '--disable-telemetry=true';
args{end+1} = '--initialize-matlab-on-startup=true';

cmdList = [{char(s.MCPBinaryPath)}, args];
fprintf('命令: %s\n\n', strjoin(cmdList, ' '));

% 启动进程
fprintf('启动 MCP 服务器...\n');
jCmd = javaArray('java.lang.String', numel(cmdList));
for k = 1:numel(cmdList)
    jCmd(k) = java.lang.String(cmdList{k});
end

pb = java.lang.ProcessBuilder(jCmd);
pb.redirectErrorStream(false);

try
    proc = pb.start();
catch ME
    fprintf('启动失败: %s\n', ME.message);
    return;
end

fprintf('进程已启动\n\n');

% 设置输入输出流
stdinStream = proc.getOutputStream();
stdoutStream = java.io.BufferedInputStream(proc.getInputStream());
stderrStream = proc.getErrorStream();
stderrReader = java.io.BufferedReader(java.io.InputStreamReader(stderrStream));

% 启动 stderr 监控
stderrTimer = timer('ExecutionMode', 'fixedRate', 'Period', 0.1, ...
    'TimerFcn', @(~,~) printStderr(stderrReader));
start(stderrTimer);

fprintf('等待 5 秒让 MATLAB 启动...\n');
pause(5);

% 检查进程是否还活着
try
    exitCode = proc.exitValue();
    fprintf('\n进程已退出，退出码: %d\n', exitCode);
    stop(stderrTimer);
    delete(stderrTimer);
    return;
catch
    fprintf('进程仍在运行\n\n');
end

% 发送 initialize 请求
fprintf('发送 initialize 请求...\n');
initMsg = struct();
initMsg.jsonrpc = '2.0';
initMsg.id = 1;
initMsg.method = 'initialize';
initMsg.params = struct();
initMsg.params.protocolVersion = '2024-11-05';
initMsg.params.capabilities = struct();
initMsg.params.clientInfo = struct('name', 'TestClient', 'version', '1.0');

jsonStr = jsonencode(initMsg);
fprintf('发送: %s\n\n', jsonStr);

line = [jsonStr, char(10)];
bytes = uint8(line);
stdinStream.write(bytes, 0, numel(bytes));
stdinStream.flush();

% 等待响应
fprintf('等待响应 (最多 60 秒)...\n');
readBuf = '';
t0 = tic;
lastCheck = tic;

while toc(t0) < 60
    % 读取 stdout
    avail = stdoutStream.available();
    if avail > 0
        fprintf('[调试] stdout有 %d 字节可读\n', avail);
        raw = zeros(1, avail, 'int8');
        nRead = stdoutStream.read(raw, 0, avail);
        if nRead > 0
            newChars = char(uint8(raw(1:nRead)));
            readBuf = [readBuf, newChars]; %#ok<AGROW>
            fprintf('[调试] 读取了 %d 字节: %s\n', nRead, strtrim(newChars));
        end
    else
        % 每5秒报告一次状态
        if toc(lastCheck) > 5
            fprintf('[调试] 已等待 %.0f 秒，stdout无数据可读\n', toc(t0));
            lastCheck = tic;
        end
    end

    % 检查是否有完整的行
    nlIdx = find(readBuf == char(10), 1);
    if ~isempty(nlIdx)
        responseLine = strtrim(readBuf(1:nlIdx-1));
        readBuf = readBuf(nlIdx+1:end);

        fprintf('\n收到响应:\n%s\n\n', responseLine);

        try
            resp = jsondecode(responseLine);
            if isfield(resp, 'result')
                fprintf('✓ 初始化成功!\n');
                fprintf('服务器信息:\n');
                disp(resp.result);
            elseif isfield(resp, 'error')
                fprintf('✗ 初始化失败:\n');
                fprintf('  错误码: %d\n', resp.error.code);
                fprintf('  错误信息: %s\n', resp.error.message);
            end
        catch ME
            fprintf('解析响应失败: %s\n', ME.message);
        end
        break;
    end

    % 检查进程是否退出
    try
        exitCode = proc.exitValue();
        fprintf('\n进程意外退出，退出码: %d\n', exitCode);
        break;
    catch
    end

    pause(0.1);
end

if toc(t0) >= 60
    fprintf('\n超时: 60秒内未收到响应\n');
end

% 清理
fprintf('\n清理资源...\n');
try; stop(stderrTimer); catch; end
try; delete(stderrTimer); catch; end
try; proc.destroy(); catch; end

fprintf('\n=== 测试结束 ===\n');

end

function printStderr(reader)
    try
        while reader.ready()
            line = char(reader.readLine());
            fprintf('[stderr] %s\n', line);
        end
    catch
    end
end
