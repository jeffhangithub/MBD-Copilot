% =============================================================================
% 文件: ThemeManager.m
% 版本: 2026-04-11
% 路径: src/+mbdc/ThemeManager.m
% -----------------------------------------------------------------------------
% 功能说明:
%   管理 MBD Copilot 的 UI 主题。提供亮色和暗色主题配色方案及主题切换功能。
%   支持自动检测 MATLAB 桌面主题。
%
% 被主程序调用:
%   是 - 被多个模块调用
%   - MBDCopilot 构造函数获取主题颜色
%   - MBDCopilot.applySettings() 检查主题变更
%   - MBDCopilot.rebuildUIWithTheme() 应用新主题
%
% 死代码:
%   否 - 所有方法均被使用
% =============================================================================

classdef ThemeManager
% mbdc.ThemeManager  Manages UI themes for MBD Copilot.
%
% Provides light and dark theme color schemes and theme switching.
%
% Usage:
%   theme = mbdc.ThemeManager.getCurrentTheme();
%   colors = mbdc.ThemeManager.getColors(theme);

    methods (Static)

        function theme = getCurrentTheme()
        % getCurrentTheme  Get the current theme setting.
        %   Returns 'dark' or 'light'
        %   Automatically detects MATLAB desktop theme if available

            % Try to detect MATLAB theme
            try
                s = settings;

                % Try different possible paths for theme setting
                matlabTheme = '';

                % Method 1: Check matlab.desktop.currentTheme
                try
                    if hasGroup(s, 'matlab') && hasGroup(s.matlab, 'desktop')
                        if hasSetting(s.matlab.desktop, 'currentTheme')
                            matlabTheme = s.matlab.desktop.currentTheme.ActiveValue;
                        end
                    end
                catch
                end

                % Method 2: Check com.mathworks.mde.desk.MLDesktop
                if isempty(matlabTheme)
                    try
                        desktop = com.mathworks.mde.desk.MLDesktop.getInstance;
                        mainFrame = desktop.getMainFrame;
                        if ~isempty(mainFrame)
                            % Check if dark mode is enabled
                            % This is a heuristic based on background color
                            bgColor = mainFrame.getBackground;
                            brightness = (bgColor.getRed + bgColor.getGreen + bgColor.getBlue) / (3 * 255);
                            if brightness < 0.5
                                matlabTheme = 'dark';
                            else
                                matlabTheme = 'light';
                            end
                        end
                    catch
                    end
                end

                if ~isempty(matlabTheme)
                    fprintf('[ThemeManager] Detected MATLAB theme: %s\n', matlabTheme);

                    % MATLAB theme names: 'default' (light), 'dark', etc.
                    if contains(lower(char(matlabTheme)), 'dark')
                        theme = 'dark';
                        fprintf('[ThemeManager] Using dark theme\n');
                        return;
                    else
                        theme = 'light';
                        fprintf('[ThemeManager] Using light theme\n');
                        return;
                    end
                end
            catch ME
                % If detection fails, fall back to saved preference
                fprintf('[ThemeManager] Theme detection failed: %s\n', ME.message);
            end

            % Fall back to user preference or default
            theme = mbdc.SettingsManager.get('Theme', 'light');  % Changed default to light
            fprintf('[ThemeManager] Using fallback theme: %s\n', theme);
            if ~ismember(theme, {'dark', 'light'})
                theme = 'light';
            end
        end

        function setTheme(theme)
        % setTheme  Set the current theme.
        %   theme : 'dark' or 'light'
            if ~ismember(theme, {'dark', 'light'})
                error('ThemeManager:InvalidTheme', 'Theme must be ''dark'' or ''light''');
            end
            mbdc.SettingsManager.set('Theme', theme);
        end

        function colors = getColors(theme)
        % getColors  Get color scheme for specified theme.
        %   theme : 'dark' or 'light'
        %   Returns struct with color fields

            if nargin < 1
                theme = mbdc.ThemeManager.getCurrentTheme();
            end

            if strcmp(theme, 'dark')
                colors = mbdc.ThemeManager.getDarkColors();
            else
                colors = mbdc.ThemeManager.getLightColors();
            end
        end

        function colors = getDarkColors()
        % getDarkColors  Dark theme color scheme (current default).
            colors.background       = [0.13 0.13 0.13];  % Main background
            colors.sidebarBg        = [0.15 0.15 0.15];  % Sidebar background
            colors.chatBg           = [0.12 0.12 0.12];  % Chat area background
            colors.panelBg          = [0.18 0.18 0.18];  % Panel/input background
            colors.buttonBg         = [0.22 0.22 0.22];  % Button background
            colors.buttonBgHover    = [0.25 0.25 0.25];  % Button hover
            colors.primaryButton    = [0.05 0.39 0.61];  % Primary button (Send)
            colors.divider          = [0.25 0.25 0.25];  % Divider line

            colors.textPrimary      = [0.90 0.90 0.90];  % Primary text
            colors.textSecondary    = [0.80 0.80 0.80];  % Secondary text
            colors.textTertiary     = [0.70 0.70 0.70];  % Tertiary text
            colors.textMuted        = [0.55 0.55 0.55];  % Muted text
            colors.textDim          = [0.45 0.45 0.45];  % Dim text (status)

            colors.accent           = [0.05 0.39 0.61];  % Accent color
            colors.success          = [0.30 0.80 0.50];  % Success/green
            colors.error            = [0.90 0.50 0.50];  % Error/red
            colors.warning          = [0.90 0.70 0.30];  % Warning/yellow
        end

        function colors = getLightColors()
        % getLightColors  Light theme color scheme.
            colors.background       = [0.95 0.95 0.95];  % Main background
            colors.sidebarBg        = [0.92 0.92 0.92];  % Sidebar background
            colors.chatBg           = [0.97 0.97 0.97];  % Chat area background
            colors.panelBg          = [1.00 1.00 1.00];  % Panel/input background
            colors.buttonBg         = [0.88 0.88 0.88];  % Button background
            colors.buttonBgHover    = [0.82 0.82 0.82];  % Button hover
            colors.primaryButton    = [0.05 0.39 0.61];  % Primary button (Send)
            colors.divider          = [0.80 0.80 0.80];  % Divider line

            colors.textPrimary      = [0.10 0.10 0.10];  % Primary text
            colors.textSecondary    = [0.20 0.20 0.20];  % Secondary text
            colors.textTertiary     = [0.30 0.30 0.30];  % Tertiary text
            colors.textMuted        = [0.45 0.45 0.45];  % Muted text
            colors.textDim          = [0.55 0.55 0.55];  % Dim text (status)

            colors.accent           = [0.05 0.39 0.61];  % Accent color
            colors.success          = [0.20 0.60 0.30];  % Success/green
            colors.error            = [0.80 0.20 0.20];  % Error/red
            colors.warning          = [0.80 0.50 0.10];  % Warning/yellow
        end

        function htmlFile = getChatHTMLPath(theme)
        % getChatHTMLPath  Get the appropriate HTML file for the theme.
        %   Returns path to chat_view.html (same for both themes, CSS handles it)
            if nargin < 1
                theme = mbdc.ThemeManager.getCurrentTheme();
            end

            % For now, use the same HTML file for both themes
            % The HTML/CSS can be extended to support theme switching via class
            htmlFile = 'chat_view.html';
        end

    end
end
