% =============================================================================
% 文件: SettingsDialog.m
% 版本: 2026-04-11
% 路径: src/+mbdc/SettingsDialog.m
% -----------------------------------------------------------------------------
% 功能说明:
%   MBD Copilot 的模态设置面板。提供 LLM 配置、MCP 配置和 UI 设置的输入界面。
%   包含 Test MCP 和 Test API 按钮用于连接测试。
%
% 被主程序调用:
%   是 - 被 MBDCopilot 调用
%   - MBDCopilot.openSettings() 打开设置对话框
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef SettingsDialog
% mbdc.SettingsDialog  Modal settings panel for MBD Copilot.
%
% Usage:
%   mbdc.SettingsDialog.open(parentFig, onSaveCallback)

    methods (Static)

        function open(parentFig, onSaveFcn)
            try
                s = mbdc.SettingsManager.getAll();
            catch ME
                error('SettingsDialog:GetSettingsFailed', ...
                    'Failed to load settings: %s', ME.message);
            end

            try
                dlg = uifigure('Name', 'MBD Copilot — Settings', ...
                    'Position', [200 200 500 460], ...
                    'Color', [0.14 0.14 0.14], ...
                    'Resize', 'off');
            catch ME
                error('SettingsDialog:CreateFigureFailed', ...
                    'Failed to create settings window: %s', ME.message);
            end

            if nargin >= 1 && ~isempty(parentFig) && isvalid(parentFig)
                try
                    dlg.Position(1:2) = parentFig.Position(1:2) + [100 80];
                catch
                    % Ignore positioning errors
                end
            end

            g = uigridlayout(dlg, [15 2]);
            g.ColumnWidth  = {160, '1x'};
            g.RowHeight    = {20, 28,  20, 28,  20, 28,  10, ...
                              20, 28,  20, 28,  20, 28,  10, 44};
            g.Padding      = [20 16 20 16];
            g.RowSpacing   = 2;
            g.ColumnSpacing = 10;
            g.BackgroundColor = [0.14 0.14 0.14];

            lc = [0.55 0.55 0.55];
            bc = [0.20 0.20 0.20];
            fc = [0.90 0.90 0.90];

            % ── LLM section ──────────────────────────────────────────── %
            mbdc.SettingsDialog.hdr(g, '── LLM Configuration ──', 1);
            mbdc.SettingsDialog.lbl(g, 'API Base URL', 2, lc);
            fBaseURL = mbdc.SettingsDialog.fld(g, s.BaseURL, 2, bc, fc);

            mbdc.SettingsDialog.lbl(g, 'API Key', 3, lc);
            fAPIKey = mbdc.SettingsDialog.fld(g, s.APIKey, 3, bc, fc);

            mbdc.SettingsDialog.lbl(g, 'Model', 4, lc);
            fModel = mbdc.SettingsDialog.fld(g, s.Model, 4, bc, fc);

            % row 7 = spacer (10px)

            % ── MCP section ──────────────────────────────────────────── %
            mbdc.SettingsDialog.hdr(g, '── MATLAB MCP Core Server ──', 8);
            mbdc.SettingsDialog.lbl(g, 'Server Binary Path', 9, lc);
            fMCPBin = mbdc.SettingsDialog.fld(g, s.MCPBinaryPath, 9, bc, fc);

            mbdc.SettingsDialog.lbl(g, 'MATLAB Root (optional)', 10, lc);
            fMATRoot = mbdc.SettingsDialog.fld(g, s.MATLABRoot, 10, bc, fc);

            mbdc.SettingsDialog.lbl(g, 'Display Mode', 11, lc);
            fDispMode = uidropdown(g, 'Items', {'desktop','nodesktop'}, ...
                'Value', s.DisplayMode, 'BackgroundColor', bc, 'FontColor', fc);
            fDispMode.Layout.Row = 11; fDispMode.Layout.Column = 2;

            mbdc.SettingsDialog.lbl(g, 'Project Path (optional)', 12, lc);
            fProjPath = mbdc.SettingsDialog.fld(g, s.ProjectPath, 12, bc, fc);

            % row 14 = spacer (10px)

            % ── UI section ──────────────────────────────────────────── %
            mbdc.SettingsDialog.hdr(g, '── UI Settings ──', 13);
            mbdc.SettingsDialog.lbl(g, 'Theme', 14, lc);
            currentTheme = mbdc.SettingsManager.get('Theme', 'dark');
            fTheme = uidropdown(g, 'Items', {'dark','light'}, ...
                'Value', currentTheme, 'BackgroundColor', bc, 'FontColor', fc);
            fTheme.Layout.Row = 14; fTheme.Layout.Column = 2;

            % ── Buttons ──────────────────────────────────────────────── %
            btnGrid = uigridlayout(g, [1 4]);
            btnGrid.Layout.Row = 15; btnGrid.Layout.Column = [1 2];
            btnGrid.ColumnWidth = {'1x', 90, 90, 90};
            btnGrid.Padding = [0 0 0 0]; btnGrid.ColumnSpacing = 8;
            btnGrid.BackgroundColor = [0.14 0.14 0.14];

            uibutton(btnGrid, 'push', 'Text', 'Test MCP', ...
                'BackgroundColor', [0.22 0.22 0.22], 'FontColor', [0.75 0.75 0.75], ...
                'ButtonPushedFcn', @(~,~) mbdc.SettingsDialog.testMCP( ...
                    fMCPBin.Value, fMATRoot.Value, fDispMode.Value, dlg));

            uibutton(btnGrid, 'push', 'Text', 'Test API', ...
                'BackgroundColor', [0.22 0.22 0.22], 'FontColor', [0.75 0.75 0.75], ...
                'ButtonPushedFcn', @(~,~) mbdc.SettingsDialog.testConn( ...
                    fBaseURL.Value, fAPIKey.Value, fModel.Value, dlg));

            uibutton(btnGrid, 'push', 'Text', 'Cancel', ...
                'BackgroundColor', [0.22 0.22 0.22], 'FontColor', [0.75 0.75 0.75], ...
                'ButtonPushedFcn', @(~,~) delete(dlg));

            uibutton(btnGrid, 'push', 'Text', 'Save', ...
                'BackgroundColor', [0.05 0.39 0.61], 'FontColor', [1 1 1], ...
                'FontWeight', 'bold', ...
                'ButtonPushedFcn', @(~,~) mbdc.SettingsDialog.doSave( ...
                    dlg, onSaveFcn, fBaseURL, fAPIKey, fModel, ...
                    fMCPBin, fMATRoot, fDispMode, fProjPath, fTheme));
        end

    end

    % ------------------------------------------------------------------ %
    methods (Static, Access = private)

        function doSave(dlg, onSaveFcn, fBaseURL, fAPIKey, fModel, ...
                        fMCPBin, fMATRoot, fDispMode, fProjPath, fTheme)
            s = struct( ...
                'APIKey',        strtrim(fAPIKey.Value), ...
                'BaseURL',       strtrim(fBaseURL.Value), ...
                'Model',         strtrim(fModel.Value), ...
                'MaxTokens',     mbdc.SettingsManager.get('MaxTokens', 8096), ...
                'MCPBinaryPath', strtrim(fMCPBin.Value), ...
                'MATLABRoot',    strtrim(fMATRoot.Value), ...
                'DisplayMode',   fDispMode.Value, ...
                'ProjectPath',   strtrim(fProjPath.Value), ...
                'Theme',         fTheme.Value, ...
                'SystemPrompt',  mbdc.SettingsManager.get('SystemPrompt', ...
                                     mbdc.SettingsManager.defaultSystemPrompt()));
            delete(dlg);
            if ~isempty(onSaveFcn)
                onSaveFcn(s);
            end
        end

        function testMCP(mcpBin, matlabRoot, dispMode, dlg)
            if isempty(strtrim(mcpBin)) || ~isfile(mcpBin)
                uialert(dlg, 'MCP binary path is empty or file does not exist.', ...
                    'MCP Test Failed', 'Icon','error');
                return;
            end
            try
                mcp = mbdc.MCPBridge(mcpBin, 'MATLABRoot', matlabRoot, ...
                    'DisplayMode', dispMode);
                mcp.start();
                tools = mcp.listTools();
                mcp.stop();
                msg = sprintf('MCP server started successfully!\n\nFound %d tools:\n%s', ...
                    numel(tools), strjoin({tools.name}, ', '));
                uialert(dlg, msg, 'MCP Test OK', 'Icon','success');
            catch ME
                uialert(dlg, ['MCP start failed: ' ME.message], ...
                    'MCP Test Failed', 'Icon','error');
            end
        end

        function testConn(baseURL, apiKey, model, dlg)
            try
                c = mbdc.ClaudeClient(apiKey, 'BaseURL', baseURL, ...
                    'Model', model, 'MaxTokens', 32);
                resp = c.sendMessage({struct('role','user','content','Reply: OK')}, '', {});
                txt = '';
                for i = 1:numel(resp.contentBlocks)
                    if strcmp(resp.contentBlocks{i}.type,'text')
                        txt = resp.contentBlocks{i}.text; break;
                    end
                end
                uialert(dlg, ['OK — response: ' txt], 'Connection OK', 'Icon','success');
            catch ME
                uialert(dlg, ME.message, 'Connection Failed', 'Icon','error');
            end
        end

        function hdr(g, text, row)
            lbl = uilabel(g, 'Text', text, 'FontSize', 10, 'FontWeight', 'bold', ...
                'FontColor', [0.5 0.5 0.5], 'BackgroundColor', [0.14 0.14 0.14]);
            lbl.Layout.Row = row; lbl.Layout.Column = [1 2];
        end

        function lbl(g, text, row, color)
            l = uilabel(g, 'Text', text, 'FontSize', 11, 'FontColor', color, ...
                'HorizontalAlignment', 'right', 'BackgroundColor', [0.14 0.14 0.14]);
            l.Layout.Row = row; l.Layout.Column = 1;
        end

        function f = fld(g, value, row, bc, fc)
            f = uieditfield(g, 'text', 'Value', char(value), ...
                'BackgroundColor', bc, 'FontColor', fc, 'FontSize', 11);
            f.Layout.Row = row; f.Layout.Column = 2;
        end

    end
end
