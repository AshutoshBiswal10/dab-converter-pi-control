%% run_improved_100kHz.m
% Runs the open-loop check and the 3 closed-loop tests on dab_cl_improved_100kHz.slx,
% saves the results, then makes the figures and the ISE table (plot_improved_only).
% Needs in the current folder: dab_cl_improved_100kHz.slx, dab_select.m, plot_improved_only.m
% Note: the solver step is 20 ns, so each 0.3 s test takes several minutes.

clear; clc
mdl = 'dab_cl_improved_100kHz';
load_system(mdl);

% 0) open-loop check (phi = 30 deg) -> about 402.5 V
dab_select(mdl, 0);
out = sim(mdl, 'StopTime', '0.1');
vo = squeeze(out.Vo.Data);
fprintf('Open-loop check: Vo = %.1f V (expected about 402.5 V)\n\n', mean(vo(out.Vo.Time > 0.09)));

% 1-3) closed-loop tests
for k = 1:3
    dab_select(mdl, k);
    tic; out = sim(mdl); fprintf('   test %d done in %.0f s\n', k, toc);
    g = @(ts) squeeze(ts.Data);
    r.t = out.Vo.Time;  r.vo = g(out.Vo);  r.vr = g(out.Vref);
    r.tphi = out.phi.Time;  r.phi = g(out.phi)*180/pi;  r.il = g(out.iL);
    e2 = (r.vr - r.vo).^2;  w1 = r.t >= 0.1 & r.t < 0.2;  w2 = r.t >= 0.2;
    r.ise = [trapz(r.t(w1), e2(w1)), trapz(r.t(w2), e2(w2))];
    R = struct('improved', r);                        %#ok<NASGU>
    save(sprintf('dab_results_test%d.mat', k), 'R');
end
dab_select(mdl, 1);                                   % leave the model on test 1
save_system(mdl);

% figures + table
plot_improved_only
