% =============================================================================
% 文件: SettingsManager.m
% 版本: 2026-04-11
% 路径: src/+mbdc/SettingsManager.m
% -----------------------------------------------------------------------------
% 功能说明:
%   通过 MATLAB preferences 持久化存储设置。所有设置存储在 'MBDCopilot'
%   preference 组下，跨 MATLAB 重启和工具箱升级保持有效。
%
% 被主程序调用:
%   是 - 被多个模块调用
%   - MBDCopilot.initBackend() 获取设置
%   - MBDCopilot.applySettings() 保存设置
%   - SettingsDialog 读取和保存设置
%   - ThemeManager.getCurrentTheme() 获取主题设置
%   - AgentLoop.buildSystemPrompt() 获取系统提示
%
% 死代码:
%   否 - 所有方法均被调用
% =============================================================================

classdef SettingsManager
% mbdc.SettingsManager  Persistent settings via MATLAB preferences.
%
% All settings are stored under the preference group 'MBDCopilot' so
% they survive MATLAB restarts and toolbox upgrades.
%
% Usage:
%   mbdc.SettingsManager.set('APIKey', 'sk-ant-...');
%   key = mbdc.SettingsManager.get('APIKey', '');

    properties (Constant, Access = private)
        GROUP = 'MBDCopilot'
    end

    methods (Static)

        function val = get(key, default)
        % get  Retrieve a preference value, or return default if not set.
            if nargin < 2, default = []; end
            if ispref(mbdc.SettingsManager.GROUP, key)
                val = getpref(mbdc.SettingsManager.GROUP, key);
            else
                val = default;
            end
        end

        function set(key, val)
        % set  Persist a preference value.
            setpref(mbdc.SettingsManager.GROUP, key, val);
        end

        function s = getAll()
        % getAll  Return a struct with all current settings (with defaults).
            s.APIKey          = mbdc.SettingsManager.get('APIKey',         '');
            s.BaseURL         = mbdc.SettingsManager.get('BaseURL',        'https://api.anthropic.com');
            s.Model           = mbdc.SettingsManager.get('Model',          'claude-sonnet-4-6');
            s.MaxTokens       = mbdc.SettingsManager.get('MaxTokens',      8096);
            s.MCPBinaryPath   = mbdc.SettingsManager.get('MCPBinaryPath',  '');
            s.MATLABRoot      = mbdc.SettingsManager.get('MATLABRoot',     '');
            s.DisplayMode     = mbdc.SettingsManager.get('DisplayMode',    'desktop');
            s.SystemPrompt    = mbdc.SettingsManager.get('SystemPrompt',   mbdc.SettingsManager.defaultSystemPrompt());
            s.ProjectPath     = mbdc.SettingsManager.get('ProjectPath',    '');
        end

        function applyAll(s)
        % applyAll  Save all fields of a settings struct at once.
            fields = fieldnames(s);
            for k = 1:numel(fields)
                mbdc.SettingsManager.set(fields{k}, s.(fields{k}));
            end
        end

        function reset()
        % reset  Remove all MBDCopilot preferences (restore defaults on next getAll).
            if ispref(mbdc.SettingsManager.GROUP)
                rmpref(mbdc.SettingsManager.GROUP);
            end
        end

        function ok = hasAPIKey()
        % hasAPIKey  Returns true if an API key has been configured.
            key = mbdc.SettingsManager.get('APIKey', '');
            ok  = ~isempty(strtrim(key));
        end

        function ok = hasMCPBinary()
        % hasMCPBinary  Returns true if an MCP server binary path is set and the
        %               file actually exists on disk.
            p  = mbdc.SettingsManager.get('MCPBinaryPath', '');
            ok = ~isempty(p) && isfile(p);
        end

        function prompt = defaultSystemPrompt()
            prompt = strjoin({
                'You are MBD Copilot, an expert MATLAB and Simulink assistant embedded'
                'directly in the MATLAB desktop environment.'
                ''
                'You can control MATLAB and Simulink by calling the evaluate_matlab_code tool.'
                'When working with Simulink models, prefer precise API calls (add_block,'
                'add_line, set_param, get_param, sim) over writing full scripts, so the user'
                'can see incremental progress in the Simulink GUI.'
                ''
                'Guidelines:'
                '- Always check what models are currently open before making changes.'
                '- After each significant change, briefly explain what you did and why.'
                '- If an operation might fail, add try/catch and report the error clearly.'
                '- Respond in the same language as the user.'
                '- Keep code concise; avoid unnecessary comments in generated code.'
            }, newline);
        end

    end
end
