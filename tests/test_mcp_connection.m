function test_mcp_connection()
% test_mcp_connection  诊断 MCP 连接问题的独立测试脚本
%
% =============================================================================
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   完整的 MCP 连接诊断工具。分步骤检查:
%   1. 检查 MCP 二进制文件是否存在
%   2. 检查 MATLAB 配置
%   3. 尝试启动 MCP 服务器进程
%   4. 测试 MCP 通信协议
%   5. 列出可用工具
%   6. 测试工具调用
%
% 被主程序调用:
%   否 - 独立诊断脚本，由用户手动运行
%
% 死代码:
%   否 - 所有代码均可能被执行用于诊断
% =============================================================================

fprintf('=== MBD Copilot MCP 连接诊断 ===\n\n');

%% 步骤 1: 检查设置
fprintf('步骤 1: 检查配置...\n');
try
    s = mbdc.SettingsManager.getAll();
    fprintf('  ✓ 成功加载设置\n');
catch ME
    fprintf('  ✗ 无法加载设置: %s\n', ME.message);
    return;
end

%% 步骤 2: 检查 MCP 二进制文件
fprintf('\n步骤 2: 检查 MCP 二进制文件...\n');
fprintf('  路径: %s\n', s.MCPBinaryPath);

if isempty(s.MCPBinaryPath)
    fprintf('  ✗ MCP 二进制路径未设置\n');
    fprintf('  请在 Settings 中设置 MCPBinaryPath\n');
    return;
end

if ~isfile(s.MCPBinaryPath)
    fprintf('  ✗ 文件不存在\n');
    fprintf('  请下载 MATLAB MCP Server:\n');
    fprintf('  https://github.com/matlab/matlab-mcp-core-server/releases/latest\n');
    return;
end

fprintf('  ✓ 文件存在\n');

% 检查文件大小
fileInfo = dir(s.MCPBinaryPath);
fprintf('  文件大小: %.2f MB\n', fileInfo.bytes / 1024 / 1024);

%% 步骤 3: 检查 MATLAB 路径
fprintf('\n步骤 3: 检查 MATLAB 配置...\n');
fprintf('  当前 MATLAB 根目录: %s\n', matlabroot);
fprintf('  MATLAB 版本: %s\n', version);

if ~isempty(s.MATLABRoot)
    fprintf('  配置的 MATLAB 根目录: %s\n', s.MATLABRoot);
    if ~isfolder(s.MATLABRoot)
        fprintf('  ⚠ 警告: 配置的路径不存在\n');
    end
else
    fprintf('  未配置 MATLABRoot (将使用 PATH 中的 MATLAB)\n');
end

%% 步骤 4: 尝试手动启动 MCP 进程
fprintf('\n步骤 4: 测试 MCP 进程启动...\n');

% 构建命令
args = {};
if ~isempty(s.MATLABRoot)
    args{end+1} = sprintf('--matlab-root=%s', s.MATLABRoot);
end
args{end+1} = sprintf('--matlab-display-mode=%s', s.DisplayMode);
args{end+1} = '--disable-telemetry=true';
args{end+1} = '--initialize-matlab-on-startup=true';

cmdList = [{char(s.MCPBinaryPath)}, args];
fprintf('  命令: %s\n', strjoin(cmdList, ' '));

% 尝试启动
fprintf('  正在启动进程...\n');
try
    jCmd = javaArray('java.lang.String', numel(cmdList));
    for k = 1:numel(cmdList)
        jCmd(k) = java.lang.String(cmdList{k});
    end

    pb = java.lang.ProcessBuilder(jCmd);
    pb.redirectErrorStream(false);
    proc = pb.start();

    fprintf('  ✓ 进程已启动 (PID 可能不可见)\n');

    % 等待一下看进程是否立即退出
    pause(2);

    try
        exitCode = proc.exitValue();
        fprintf('  ✗ 进程立即退出，退出码: %d\n', exitCode);

        % 尝试读取 stderr
        stderrStream = proc.getErrorStream();
        reader = java.io.BufferedReader(java.io.InputStreamReader(stderrStream));
        fprintf('  错误输出:\n');
        while reader.ready()
            line = char(reader.readLine());
            fprintf('    %s\n', line);
        end
        return;
    catch
        fprintf('  ✓ 进程仍在运行\n');
    end

    %% 步骤 5: 测试 MCP 通信
    fprintf('\n步骤 5: 测试 MCP 通信...\n');

    try
        % 创建 MCPBridge 实例（使用已启动的进程）
        fprintf('  创建 MCPBridge 实例...\n');
        bridge = mbdc.MCPBridge(s.MCPBinaryPath, ...
            'MATLABRoot', s.MATLABRoot, ...
            'DisplayMode', s.DisplayMode);

        % 手动设置进程（跳过 start()）
        bridge.Process = proc;
        bridge.StdIn = proc.getOutputStream();
        bridge.StdOutBuf = java.io.BufferedInputStream(proc.getInputStream());
        bridge.IsRunning = true;

        % 启动 stderr 排水
        stderrStream = proc.getErrorStream();
        reader = java.io.BufferedReader(java.io.InputStreamReader(stderrStream));
        stderrTimer = timer('ExecutionMode', 'fixedRate', 'Period', 0.2, ...
            'TimerFcn', @(~,~) drainStderr(reader));
        start(stderrTimer);

        fprintf('  等待 MATLAB 启动 (10秒)...\n');
        pause(10);

        fprintf('  发送 initialize 请求...\n');
        try
            bridge.initialize();
            fprintf('  ✓ 初始化成功!\n');

            fprintf('\n步骤 6: 列出可用工具...\n');
            tools = bridge.fetchToolList();
            fprintf('  找到 %d 个工具:\n', numel(tools));
            for i = 1:numel(tools)
                fprintf('    - %s\n', tools(i).name);
            end

            fprintf('\n步骤 7: 测试工具调用...\n');
            result = bridge.callTool('evaluate_matlab_code', struct('code', '2+2'));
            if result.isError
                fprintf('  ✗ 工具调用失败: %s\n', result.content);
            else
                fprintf('  ✓ 工具调用成功!\n');
                fprintf('  结果: %s\n', result.content);
            end

            fprintf('\n=== 诊断完成: MCP 连接正常! ===\n');

        catch ME
            fprintf('  ✗ 初始化失败: %s\n', ME.message);
            fprintf('  详细错误:\n');
            for k = 1:length(ME.stack)
                fprintf('    %s (line %d)\n', ME.stack(k).name, ME.stack(k).line);
            end
        end

        % 清理
        try; stop(stderrTimer); delete(stderrTimer); catch; end
        try; bridge.stop(); catch; end

    catch ME
        fprintf('  ✗ 创建 MCPBridge 失败: %s\n', ME.message);
    end

    % 清理进程
    try; proc.destroy(); catch; end

catch ME
    fprintf('  ✗ 启动失败: %s\n', ME.message);
    fprintf('  详细错误:\n');
    for k = 1:length(ME.stack)
        fprintf('    %s (line %d)\n', ME.stack(k).name, ME.stack(k).line);
    end
end

fprintf('\n=== 诊断结束 ===\n');

end

function drainStderr(reader)
    try
        while reader.ready()
            line = char(reader.readLine());
            fprintf('[MCP stderr] %s\n', line);
        end
    catch
    end
end
