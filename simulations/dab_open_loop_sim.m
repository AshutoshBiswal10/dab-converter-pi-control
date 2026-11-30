%% dab_open_loop_sim.m
% Open-loop DAB converter (800 V -> 400 V, 2 kW, SPS modulation) simulated directly in MATLAB
% (no Simulink). It uses the same circuit values as dab_open_loop_100kHz.slx and makes the same
% open-loop graphs: load voltage, load current, inductor voltage, inductor current, capacitor
% current and the voltages across the secondary switches S5-S8.
%
% Model:
%   - ideal square-wave bridges, 50% duty, secondary delayed by td = (phi/360)*Ts
%   - ideal 2:1 transformer (magnetizing current neglected)
%   - series inductor Lr with winding resistance RL, MOSFET on-resistance Ron
%   - output capacitor Co with resistive load Ro
% The circuit equations are solved with a fixed time step of Ts/1200 (1200 steps per period),
% so a 30 deg phase shift is exactly 100 steps.
%
% Change fs (and Lr) at the top to simulate another frequency, e.g. fs = 20e3, Lr = 1.1e-3.

clear; clc; close all
% IEEE figure style: Times New Roman, 8 pt labels, figure drawn at its printed size
set(groot, 'defaultAxesFontName', 'Times New Roman', 'defaultTextFontName', 'Times New Roman', ...
    'defaultLegendFontName', 'Times New Roman', 'defaultAxesFontSize', 8, 'defaultLegendFontSize', 7, ...
    'defaultAxesTitleFontSizeMultiplier', 1, 'defaultAxesLabelFontSizeMultiplier', 1);

%% Parameters
Vin  = 800;          % input voltage (V)
n    = 2;            % turns ratio N1/N2
fs   = 100e3;        % switching frequency (Hz)
Lr   = 220e-6;       % series inductance (H)
RL   = 1;            % inductor winding resistance (ohm)
Ron  = 0.1;          % MOSFET on-resistance (ohm)
Co   = 104.17e-6;    % output capacitance (F)
Ro   = 80;           % load resistance (ohm)
Rsn  = 1e5;          % MOSFET snubber resistance (ohm), as in the Simulink model
phi  = 30;           % phase shift (deg)
Tend = 0.1;          % simulation time (s)

%% Time step and switching pattern
Ts  = 1/fs;
Np  = 1200;                      % steps per switching period
dt  = Ts/Np;
kd  = round(phi/360*Np);         % phase-shift delay in steps (100 steps for 30 deg)
N   = round(Tend/dt);            % total number of steps
Req = RL + 2*Ron + n^2*2*Ron;    % series resistance referred to the primary

% Store every step inside the zoom window (69-86 ms) and every 'dec'-th step elsewhere,
% so the waveform details are exact but the arrays stay small.
dec  = 20;
zoom = [0.069 0.086];                         % s
M    = floor(N/dec) + round(diff(zoom)/dt) + 10;
t_s  = zeros(M,1);  vo_s = zeros(M,1);  il_s = zeros(M,1);
vl_s = zeros(M,1);  ic_s = zeros(M,1);  sg_s = zeros(M,1);

%% Simulation
iL = 0;  vo = 0;  m = 0;
fprintf('Simulating %d steps ...\n', N); tic
for k = 0:N
    pg = mod(k, Np)      < Np/2;     % primary bridge:   1 -> +Vin, 0 -> -Vin
    sg = mod(k - kd, Np) < Np/2;     % secondary bridge: delayed by td
    vp = Vin*(2*pg - 1);             % primary bridge voltage
    s  = 2*sg - 1;                   % secondary bridge state (+1 / -1)

    diL = (vp - n*s*vo - Req*iL)/Lr;          % inductor current derivative
    iC  = n*s*iL - vo/Ro - 2*vo/Rsn;          % capacitor current (KCL at output node)

    t = k*dt;
    if mod(k, dec) == 0 || (t >= zoom(1) && t <= zoom(2))
        m = m + 1;
        t_s(m)  = t;
        vo_s(m) = vo;
        il_s(m) = iL;
        vl_s(m) = Lr*diL + RL*iL;             % voltage across the series RL branch
        ic_s(m) = iC;
        sg_s(m) = sg;
    end

    iL = iL + diL*dt;                         % forward Euler integration
    vo = vo + iC/Co*dt;
end
fprintf('Done in %.1f s.\n', toc);
t_s = t_s(1:m); vo_s = vo_s(1:m); il_s = il_s(1:m);
vl_s = vl_s(1:m); ic_s = ic_s(1:m); sg_s = sg_s(1:m);

t_ms = t_s*1e3;                               % time in ms for the plots
io_s = vo_s/Ro;                               % load current
% secondary switch voltages: S5 and S8 conduct when sg = 1, S6 and S7 when sg = 0
vS5 = vo_s.*(1 - sg_s);  vS8 = vS5;
vS6 = vo_s.*sg_s;        vS7 = vS6;

%% Key values (steady state, inside the zoom window)
w = t_s >= 0.075 & t_s <= 0.085;
fprintf('\nOutput voltage   : %.1f V\n', mean(vo_s(w)));
fprintf('Load current     : %.3f A\n', mean(io_s(w)));
fprintf('Inductor current : %+.2f A / %+.2f A (max / min)\n', max(il_s(w)), min(il_s(w)));
fprintf('Inductor voltage : %+.0f V / %+.0f V (max / min)\n', max(vl_s(w)), min(vl_s(w)));
fprintf('Capacitor current: %+.2f A / %+.2f A (max / min)\n', max(ic_s(w)), min(ic_s(w)));
fprintf('Output ripple    : %.3f V\n', max(vo_s(w)) - min(vo_s(w)));

%% Plot windows (ms): a few switching periods in steady state
Tms = Ts*1e3;
win_vl = [69.85, 69.85 + 6*Tms];
win_il = [81.47, 81.47 + 5*Tms];
win_ic = [84.90, 84.90 + 3*Tms];
win_sw = [71.97, 71.97 + 7*Tms];

%% Figures (same style as the Simulink scope exports)
% Each figure is saved twice: a vector PDF (sharp at any zoom, best for LaTeX) and a 300 dpi PNG.
% exportgraphics needs MATLAB R2020a or newer.
% (save_both is a local function at the end of this file.)
mkfig = @() figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 3.3 2.4]);   % fits 0.45\textwidth
% Plot only the points each figure needs, so the vector PDFs stay small:
full = mod(round(t_s/dt), 200) == 0;                 % 0-100 ms plots: one point every 200 steps
inw  = @(w) t_ms >= w(1) & t_ms <= w(2);             % zoom plots: every step inside the window
style = @() set(gca, 'FontSize', 8, 'LineWidth', 0.5, 'XGrid', 'on', 'YGrid', 'on', 'GridAlpha', 0.35);

mkfig(); plot(t_ms(full), vo_s(full), 'k', 'LineWidth', 0.9); style();
xlim([0 Tend*1e3]); ylim([-50 450]);
xlabel('Time (ms)'); ylabel('Load Voltage (V)'); legend('Load Voltage', 'Location', 'northeast');
save_both('ol_load_voltage');

mkfig(); plot(t_ms(full), io_s(full), 'k', 'LineWidth', 0.9); style();
xlim([0 Tend*1e3]); ylim([-0.6 5.6]);
xlabel('Time (ms)'); ylabel('Load Current (A)'); legend('Load Current', 'Location', 'northeast');
save_both('ol_load_current');

i = inw(win_vl); mkfig(); plot(t_ms(i), vl_s(i), 'k', 'LineWidth', 0.8); style();
xlim(win_vl); ylim([-2000 2000]);
xlabel('Time (ms)'); ylabel('Inductor Voltage (V)'); legend('Inductor Voltage', 'Location', 'northeast');
save_both('ol_inductor_voltage');

i = inw(win_il); mkfig(); plot(t_ms(i), il_s(i), 'k', 'LineWidth', 0.8); style();
xlim(win_il); ylim([-13 13]);
xlabel('Time (ms)'); ylabel('Inductor Current (A)'); legend('Inductor Current', 'Location', 'northeast');
save_both('ol_inductor_current');

i = inw(win_ic); mkfig(); plot(t_ms(i), ic_s(i), 'k', 'LineWidth', 0.8); style();
xlim(win_ic); ylim([-38 44]);
xlabel('Time (ms)'); ylabel('Capacitor current (A)'); legend('Capacitor Current', 'Location', 'northeast');
save_both('ol_capacitor_current');

figure('Color', 'w', 'Units', 'inches', 'Position', [1 1 3.3 3.9]);
V  = {vS5, vS7, vS6, vS8};
nm = {'S5', 'S7', 'S6', 'S8'};
for j = 1:4
    subplot(4, 1, j);
    i = inw(win_sw);
    plot(t_ms(i), V{j}(i), 'k', 'LineWidth', 0.8); style(); set(gca, 'FontSize', 7);
    xlim(win_sw); ylim([-50 450]);
    ylabel(sprintf('Switch %s Voltage (V)', nm{j}));
    xlabel('Time (ms)');
    legend(sprintf('Voltage Measurement %s', nm{j}), 'Location', 'northeast');
end
save_both('ol_switch_voltages');

fprintf('\nSaved (PDF + PNG): ol_load_voltage, ol_load_current, ol_inductor_voltage,\n');
fprintf('                   ol_inductor_current, ol_capacitor_current, ol_switch_voltages\n');

%% Local function (must stay at the end of the script)
function save_both(name)
    exportgraphics(gcf, [name '.pdf'], 'ContentType', 'vector');
    exportgraphics(gcf, [name '.png'], 'Resolution', 300);
end
