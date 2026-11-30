%% plot_improved_only.m
% Figures and ISE table for the IMPROVED closed loop only (no comparison).
% Uses the saved results dab_results_test1/2/3.mat (no new simulation).
% IMPORTANT: run it in the folder of the 100 kHz run (the .mat files made by run_improved_100kHz.m).
%            The ISE values should then be about 12.86 / 9.03, 0.30 / 0.30 and 0.87 / 0.85.
% Output: cl_test1.pdf, cl_test2.pdf, cl_test3.pdf (vector) and improved_ISE_100kHz.csv
% Needs MATLAB R2020a or newer (tiledlayout, exportgraphics). Fonts: Times New Roman, embedded.
clear; clc
% IEEE figure style: Times New Roman, 8 pt labels, figure drawn at its printed size
set(groot, 'defaultAxesFontName', 'Times New Roman', 'defaultTextFontName', 'Times New Roman', ...
    'defaultLegendFontName', 'Times New Roman', 'defaultAxesFontSize', 8, 'defaultLegendFontSize', 7, ...
    'defaultAxesTitleFontSizeMultiplier', 1, 'defaultAxesLabelFontSizeMultiplier', 1);
names = {'Reference tracking (400 \rightarrow 500 \rightarrow 400 V)', ...
         'Input voltage variation (800 \rightarrow 900 \rightarrow 800 V)', ...
         'Load variation (80 \rightarrow 100 \rightarrow 80 \Omega)'};
short = {'Reference tracking', 'Input voltage variation', 'Load variation'};
c  = [0.85 0.3 0.6];
Tsw = 1e-5;                                   % switching period (100 kHz)
rows = {};
for k = 1:3
    S = load(sprintf('dab_results_test%d.mat', k));
    r = S.R.improved;
    t  = r.t(:);  vo = r.vo(:);  vr = r.vr(:);  il = r.il(:);

    % --- keep the vector PDF small: plot fewer points (the curves look the same) ---
    dts = t(2) - t(1);                        % logging step (1 us)
    d   = max(1, round(20e-6/dts));           % voltage curves: one point every 20 us
    iv  = 1:d:numel(t);
    % inductor current: draw the envelope (max and min in each switching period)
    np  = max(1, round(Tsw/dts));             % samples per period
    nb  = floor(numel(il)/np);
    ilb = reshape(il(1:nb*np), np, nb);
    te  = t(1:np:nb*np);
    ilmax = max(ilb, [], 1)';  ilmin = min(ilb, [], 1)';
    ip  = 1:max(1, round(20e-6/(r.tphi(2) - r.tphi(1)))):numel(r.tphi);

    f = figure('Name', short{k}, 'Color', 'w', 'Units', 'inches', 'Position', [1 1 3.5 4.4]);   % one IEEE column
    tl = tiledlayout(f, 4, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    % (a) whole test - title left out, the figure caption names the test
    ax = nexttile(tl, [1 2]); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
    plot(ax, t(iv), vr(iv), 'k--', 'LineWidth', 0.7, 'DisplayName', 'Reference');
    plot(ax, t(iv), vo(iv), 'Color', c, 'LineWidth', 0.9, 'DisplayName', 'Output');
    ylabel(ax, 'Voltage (V)'); xlabel(ax, 'Time (s)'); xlim(ax, [0 t(end)]);
    legend(ax, 'Location', 'southeast', 'FontSize', 6, 'Box', 'off');

    % (b), (c) zoom on the two changes, with the ISE of each
    zw = [0.095 0.15; 0.195 0.25];
    for z = 1:2
        ax = nexttile(tl); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
        iz = find(t >= zw(z,1) & t <= zw(z,2));
        iz = iz(1:max(1, round(5e-6/dts)):end);   % 5 us spacing inside the zoom window
        plot(ax, t(iz), vr(iz), 'k--', 'LineWidth', 0.7); plot(ax, t(iz), vo(iz), 'Color', c, 'LineWidth', 0.9);
        xlim(ax, zw(z,:)); xticks(ax, zw(z,1)+0.005 : 0.02 : zw(z,2));   % 0.10 0.12 0.14 / 0.20 0.22 0.24
        if z == 1, ylabel(ax, 'Voltage (V)'); end
        xlabel(ax, 'Time (s)');
        title(ax, sprintf('ISE = %.2f', r.ise(z)), 'FontWeight', 'normal', 'FontSize', 7);
    end

    % (d) inductor current envelope
    ax = nexttile(tl, [1 2]); grid(ax, 'on'); box(ax, 'on'); hold(ax, 'on');
    fill(ax, [te; flipud(te)], [ilmax; flipud(ilmin)], [0.3 0.3 0.3], 'EdgeColor', 'none');
    ylabel(ax, 'Current (A)'); xlabel(ax, 'Time (s)'); xlim(ax, [0 t(end)]);

    % (e) phase shift
    ax = nexttile(tl, [1 2]); grid(ax, 'on'); box(ax, 'on');
    plot(ax, r.tphi(ip), r.phi(ip), 'Color', c, 'LineWidth', 0.9);
    ylabel(ax, 'Phase shift (deg)'); xlabel(ax, 'Time (s)'); xlim(ax, [0 t(end)]);

    exportgraphics(f, sprintf('cl_test%d.pdf', k), 'ContentType', 'vector');
    rows(end+1, :) = {short{k}, r.ise(1), r.ise(2), max(vo(t > 0.1)), min(vo(t > 0.1))}; %#ok<SAGROW>
end
T = cell2table(rows, 'VariableNames', {'Test', 'ISE_step_0p1s', 'ISE_step_0p2s', 'Vo_max_V', 'Vo_min_V'});
disp(T); writetable(T, 'improved_ISE_100kHz.csv');
fprintf('Saved: cl_test1.pdf, cl_test2.pdf, cl_test3.pdf and improved_ISE_100kHz.csv\n');
