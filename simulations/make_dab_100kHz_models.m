function make_dab_100kHz_models()
%MAKE_DAB_100KHZ_MODELS  Build the 100 kHz DAB models (improved controller).
%
%   Put dab_open_loop_100kHz.slx (or your 20 kHz dab_open_loop_fixed.slx) in the current
%   folder and run:   make_dab_100kHz_models
%
%   Changes from the 20 kHz version (fs x Lr is kept constant, so the power equation,
%   the plant model and the PI gains do not change):
%     switching frequency  20 kHz  -> 100 kHz   (Tsw = 10 us)
%     series inductor Lr   1.1 mH  -> 220 uH
%     solver step          0.1 us  -> 20 ns     (phase resolution stays 0.72 deg)
%     PI and phase update  50 us   -> 10 us     (once per switching period)
%
%   It makes:
%     dab_open_loop_100kHz.slx       - open loop, phi = 30 deg (expected Vo about 402.5 V)
%     dab_cl_improved_100kHz.slx     - closed loop: discrete PI (Kp = 0.0066, Ki = 1.1),
%                                      phi limited to 0..pi/2, clamping anti-windup,
%                                      input-voltage step and load step test circuits

ol = 'dab_open_loop_100kHz';
if exist([ol '.slx'], 'file') ~= 4
    src20 = 'dab_open_loop_fixed';
    assert(exist([src20 '.slx'], 'file') == 4, 'Put %s.slx or %s.slx in the current folder.', ol, src20);
    copyfile([src20 '.slx'], [ol '.slx'], 'f'); fileattrib([ol '.slx'], '+w');
    load_system(ol);
    set_param(getb(ol, '^Series RLC Branch1$'), 'Inductance', '220e-6');
    pg = find_system(ol, 'SearchDepth', 1, 'FindAll', 'on', 'Type', 'block', 'BlockType', 'DiscretePulseGenerator');
    for h = pg(:)'
        set_param(h, 'Period', '1/100000');
        if ~strcmp(get_param(h, 'PhaseDelay'), '0'), set_param(h, 'PhaseDelay', '8.333e-7'); end
    end
    save_system(ol); close_system(ol, 0);
    fprintf('Created %s.slx from %s.slx\n', ol, src20);
end
build_one(ol, 'dab_cl_improved_100kHz');
fprintf('\nDone. Run run_improved_100kHz to make all results and figures.\n');
end

% =====================================================================================
function build_one(src, mdl)
Tsw = 1e-5;      % switching period (100 kHz)
Tstep = 2e-8;    % solver step
if bdIsLoaded(mdl), close_system(mdl, 0); end
if bdIsLoaded(src), close_system(src, 0); end
copyfile([src '.slx'], [mdl '.slx'], 'f');
fileattrib([mdl '.slx'], '+w');
load_system(mdl);
fprintf('\n=== Building %s ===\n', mdl);

%% 1. Remove the old gate source (2 pulse generators + 2 NOT gates) and their lines
old = [find_system(mdl, 'SearchDepth', 1, 'FindAll', 'on', 'Type', 'block', 'BlockType', 'DiscretePulseGenerator');
       find_system(mdl, 'SearchDepth', 1, 'FindAll', 'on', 'Type', 'block', 'BlockType', 'Logic')];
for h = old(:)'
    lh = get_param(h, 'LineHandles');
    l = [lh.Inport(:); lh.Outport(:)];
    for k = 1:numel(l)
        if l(k) > 0 && ishandle(l(k)), delete_line(l(k)); end
    end
    delete_block(h);
end
fprintf('Removed %d old gate blocks.\n', numel(old));

%% 2. Existing blocks of your model
M = zeros(1, 8);
for k = 1:8, M(k) = getb(mdl, sprintf('^Mosfet%d$', k)); end
vo_meas = getb(mdl, '^Load Voltage');
il_meas = getb(mdl, '^Inductor Current');
dc800   = getb(mdl, '^800V$');
rload   = getb(mdl, '^80 ohm$');
vmS1    = getb(mdl, '^Voltage Measurement S1$');
vmS3    = getb(mdl, '^Voltage Measurement S3$');
scope5  = getb(mdl, '^Scope5$');
pg      = getb(mdl, '^powergui$');

%% 3. Solver and powergui
set_param(pg, 'SimulationMode', 'Discrete', 'SampleTime', num2str(Tstep));
set_param(mdl, 'SolverType', 'Fixed-step');
set_param(mdl, 'Solver', 'FixedStepDiscrete');     % all controller blocks are discrete
set_param(mdl, 'FixedStep', num2str(Tstep), 'StopTime', '0.3', 'ReturnWorkspaceOutputs', 'on');
try, set_param(mdl, 'EnableMultiTasking', 'off'); end %#ok<TRYNC>
try, set_param(mdl, 'AutoInsertRateTranBlk', 'on'); end %#ok<TRYNC>

%% 4. Test signals: window w(t) = 1 for 0.1 s <= t < 0.2 s
y0 = 820;
s1 = ab(mdl, 'simulink/Sources/Step', 'Step 0.1s', [-300 y0 -270 y0+30], 'Time', '0.1', 'Before', '0', 'After', '1');
s2 = ab(mdl, 'simulink/Sources/Step', 'Step 0.2s', [-300 y0+60 -270 y0+90], 'Time', '0.2', 'Before', '0', 'After', '-1');
w  = ab(mdl, 'simulink/Math Operations/Sum', 'Window', [-230 y0+20 -210 y0+70], 'Inputs', '++', 'IconShape', 'rectangular');
sl(mdl, s1, 1, w, 1); sl(mdl, s2, 1, w, 2);
gref = ab(mdl, 'simulink/Math Operations/Gain', 'dVref',     [-170 y0      -130 y0+30],  'Gain', '100');
gvin = ab(mdl, 'simulink/Math Operations/Gain', 'vin_step',  [-170 y0+60   -130 y0+90],  'Gain', '0');
gld  = ab(mdl, 'simulink/Math Operations/Gain', 'load_step', [-170 y0+120  -130 y0+150], 'Gain', '0');
sl(mdl, w, 1, gref, 1); sl(mdl, w, 1, gvin, 1); sl(mdl, w, 1, gld, 1);

cref = ab(mdl, 'simulink/Sources/Constant', 'Vref0', [-170 y0-60 -130 y0-30], 'Value', '400');
vref = ab(mdl, 'simulink/Math Operations/Sum', 'Vref', [-90 y0-40 -70 y0+20], 'Inputs', '++', 'IconShape', 'rectangular');
sl(mdl, cref, 1, vref, 1); sl(mdl, gref, 1, vref, 2);

%% 5. Input-voltage step circuit: 100 V source + half bridge (MA on -> 900 V, MB on -> 800 V)
v100 = cp(mdl, dc800, 'Vin step 100V',   [-250 175 -230 210]);  set_param(v100, 'Amplitude', '100');
ma   = cp(mdl, M(1),  'Vin switch MA',   [-340 90 -296 150]);
mb   = cp(mdl, M(1),  'Vin switch MB',   [-340 240 -296 300]);
iin  = cp(mdl, il_meas, 'Input Current', [-160 60 -130 85]);
% take the 800 V (+) terminal out of the + rail, then feed the + rail through Input Current
% The + rail of your model joins 5 ports: 800V(+), Mosfet1(d), Mosfet2(d), Meas S1(+), Meas S3(+).
% Free all 5 ports (a branched line is removed segment by segment), then rebuild the rail
% through "Input Current".
rail = {dc800, 'R', 1; M(1), 'L', 1; M(2), 'L', 1; vmS1, 'L', 1; vmS3, 'L', 1};
for pass = 1:6
    for k = 1:size(rail, 1)
        lh = get_param(rail{k,1}, 'LineHandles');
        f = lh.([rail{k,2} 'Conn']);
        if f(rail{k,3}) > 0, delete_line(f(rail{k,3})); end
    end
end
for k = 1:size(rail, 1)
    lh = get_param(rail{k,1}, 'LineHandles');
    f = lh.([rail{k,2} 'Conn']);
    assert(f(rail{k,3}) < 0, 'Could not free a port of the + rail (%s). Send this message.', ...
           get_param(rail{k,1}, 'Name'));
end
fprintf('+ rail freed.\n');
pc(mdl, iin, 'R', 1, M(1), 'L', 1);
pc(mdl, iin, 'R', 1, M(2), 'L', 1);
pc(mdl, iin, 'R', 1, vmS1, 'L', 1);
pc(mdl, iin, 'R', 1, vmS3, 'L', 1);
pc(mdl, dc800, 'R', 1, v100, 'L', 1);     % X : +800 V
pc(mdl, dc800, 'R', 1, mb,   'R', 1);
pc(mdl, v100,  'R', 1, ma,   'L', 1);     % Y : +900 V
pc(mdl, iin,   'L', 1, ma,   'R', 1);     % Z : switched node
pc(mdl, iin,   'L', 1, mb,   'L', 1);
one1 = ab(mdl, 'simulink/Sources/Constant', 'one_a', [-90 y0+100 -60 y0+120], 'Value', '1');
gmb  = ab(mdl, 'simulink/Math Operations/Sum', 'gate MB', [-30 y0+70 -10 y0+130], 'Inputs', '+-', 'IconShape', 'rectangular');
sl(mdl, one1, 1, gmb, 1); sl(mdl, gvin, 1, gmb, 2);
sl(mdl, gvin, 1, ma, 1);  sl(mdl, gmb, 1, mb, 1);
c800 = ab(mdl, 'simulink/Sources/Constant', 'Vin_nom', [-90 y0+220 -60 y0+240], 'Value', '800');
g100 = ab(mdl, 'simulink/Math Operations/Gain', 'x100', [-90 y0+260 -50 y0+290], 'Gain', '100');
vinc = ab(mdl, 'simulink/Math Operations/Sum', 'Vin_cmd', [-20 y0+220 0 y0+290], 'Inputs', '++', 'IconShape', 'rectangular');
sl(mdl, gvin, 1, g100, 1); sl(mdl, c800, 1, vinc, 1); sl(mdl, g100, 1, vinc, 2);

%% 6. Load step circuit: 100 ohm || (400 ohm + MOSFET ML)  -> 80 ohm (ML on) / 100 ohm (ML off)
set_param(rload, 'Resistance', '100');
ml   = cp(mdl, M(1),  'Load switch ML', [1700 240 1744 300]);
r400 = cp(mdl, rload, '400 ohm',        [1706 340 1744 420]);  set_param(r400, 'Resistance', '400');
set_param(rload, 'Name', '100 ohm');
pc(mdl, ml,   'L', 1, rload, 'L', 1);
pc(mdl, ml,   'R', 1, r400,  'L', 1);
pc(mdl, r400, 'R', 1, rload, 'R', 1);
one2 = ab(mdl, 'simulink/Sources/Constant', 'one_b', [-90 y0+160 -60 y0+180], 'Value', '1');
gml  = ab(mdl, 'simulink/Math Operations/Sum', 'gate ML', [-30 y0+140 -10 y0+200], 'Inputs', '+-', 'IconShape', 'rectangular');
sl(mdl, one2, 1, gml, 1); sl(mdl, gld, 1, gml, 2); sl(mdl, gml, 1, ml, 1);

%% 7. Voltage controller
x0 = 60;
err = ab(mdl, 'simulink/Math Operations/Sum', 'Error', [x0 y0-40 x0+20 y0+20], 'Inputs', '+-', 'IconShape', 'rectangular');
% one-step (20 ns) unit delay on the measured Vo: it breaks the algebraic loop
% (PI -> gates -> switches -> Vo -> PI) and has no visible effect.
ud = ab(mdl, 'simulink/Discrete/Unit Delay', 'Vo sample', [x0-40 y0+40 x0-10 y0+70], 'SampleTime', num2str(Tstep));
sl(mdl, vo_meas, 1, ud, 1);
sl(mdl, vref, 1, err, 1); sl(mdl, ud, 1, err, 2);
pid = ab(mdl, 'simulink/Discrete/Discrete PID Controller', 'PI controller', [x0+60 y0-40 x0+160 y0+20], ...
         'Controller', 'PI', 'P', '0.0066', 'I', '1.1', 'SampleTime', num2str(Tsw), ...
         'IntegratorMethod', 'Forward Euler', 'LimitOutput', 'on', ...
         'UpperSaturationLimit', 'pi/2', 'LowerSaturationLimit', '0');
set_param(pid, 'AntiWindupMode', 'clamping');
sl(mdl, err, 1, pid, 1);
ccl = ab(mdl, 'simulink/Sources/Constant', 'closed_loop', [x0+190 y0+40 x0+240 y0+60], 'Value', '1');
cpo = ab(mdl, 'simulink/Sources/Constant', 'phi_open',    [x0+190 y0+80 x0+240 y0+100], 'Value', 'pi/6');
swi = ab(mdl, 'simulink/Signal Routing/Switch', 'open or closed loop', [x0+270 y0-20 x0+300 y0+90], ...
         'Criteria', 'u2 >= Threshold', 'Threshold', '0.5');
sl(mdl, pid, 1, swi, 1); sl(mdl, ccl, 1, swi, 2); sl(mdl, cpo, 1, swi, 3);
zoh = ab(mdl, 'simulink/Discrete/Zero-Order Hold', 'phi hold Tsw', [x0+330 y0+20 x0+360 y0+50], 'SampleTime', num2str(Tsw));
sl(mdl, swi, 1, zoh, 1);

%% 8. Single-phase-shift modulator (replaces the pulse generators)
clk = ab(mdl, 'simulink/Sources/Clock', 'Clock', [x0+330 y0-60 x0+350 y0-40]);
mux = ab(mdl, 'simulink/Signal Routing/Mux', 'Mux t phi', [x0+400 y0-60 x0+405 y0+50], 'Inputs', '2');
sl(mdl, clk, 1, mux, 1); sl(mdl, zoh, 1, mux, 2);
h = Tstep/2;                                             % half solver step (no edge round-off)
x1 = sprintf('(u(1)+%g)', h);
x2 = sprintf('(u(1)+%g-u(2)*%.10g)', h, Tsw/(2*pi));    % time delayed by phi
r1 = sprintf('(%s-%g*floor(%s/%g))', x1, Tsw, x1, Tsw); % rem(t, Tsw)
r2 = sprintf('(%s-%g*floor(%s/%g))', x2, Tsw, x2, Tsw);
G = {'g1 S1 S4',  [r1 sprintf('<%g',  Tsw/2)], [1 4];
     'g1n S2 S3', [r1 sprintf('>=%g', Tsw/2)], [2 3];
     'g2 S5 S8',  [r2 sprintf('<%g',  Tsw/2)], [5 8];
     'g2n S6 S7', [r2 sprintf('>=%g', Tsw/2)], [6 7]};
for k = 1:4
    g = ab(mdl, 'simulink/User-Defined Functions/Fcn', G{k,1}, ...
           [x0+460 y0-80+60*(k-1) x0+700 y0-50+60*(k-1)], 'Expr', G{k,2});
    sl(mdl, mux, 1, g, 1);
    for s = G{k,3}, sl(mdl, g, 1, M(s), 1); end
    if k == 1, sl(mdl, g, 1, scope5, 1); end
end

%% 9. Logging and scope
r2d = ab(mdl, 'simulink/Math Operations/Gain', 'rad2deg', [x0+420 y0+90 x0+460 y0+120], 'Gain', '180/pi');
sl(mdl, zoh, 1, r2d, 1);
lg = {'Vo', vo_meas; 'Vref', vref; 'phi', zoh; 'iL', il_meas; 'Iin', iin; 'Vin', vinc};
for k = 1:size(lg, 1)
    t = ab(mdl, 'simulink/Sinks/To Workspace', ['log ' lg{k,1}], [x0+780 y0+40*(k-1) x0+860 y0+25+40*(k-1)], ...
           'VariableName', lg{k,1}, 'SaveFormat', 'Timeseries', 'Decimation', '50');   % 1 us samples
    sl(mdl, lg{k,2}, 1, t, 1);
end
sc = ab(mdl, 'simulink/Sinks/Scope', 'Closed-loop Scope', [x0+900 y0 x0+940 y0+100], 'NumInputPorts', '3');
sl(mdl, vref, 1, sc, 1); sl(mdl, vo_meas, 1, sc, 2); sl(mdl, r2d, 1, sc, 3);

save_system(mdl);

%% 10. Self-test: 30 ms open loop at phi = 30 deg -> Vo about 390 V
set_param(ccl, 'Value', '0');
fprintf('Self-test (30 ms open loop) ... ');
out = sim(mdl, 'StopTime', '0.03');
vo = squeeze(out.Vo.Data);  vin = squeeze(out.Vin.Data);  iL = squeeze(out.iL.Data);
fprintf('Vo(30 ms) = %.1f V, Vin = %.0f V, iL max = %.2f A\n', vo(end), vin(end), max(abs(iL)));
if vo(end) > 350 && vo(end) < 410
    fprintf('SELF-TEST PASSED for %s\n', mdl);
else
    warning('SELF-TEST FAILED for %s: expected Vo about 390 V. Send this output.', mdl);
end
set_param(ccl, 'Value', '1');
save_system(mdl);
end

% =====================================================================================
function h = getb(mdl, pattern)
h = find_system(mdl, 'SearchDepth', 1, 'FindAll', 'on', 'Regexp', 'on', 'Type', 'block', 'Name', pattern);
assert(numel(h) == 1, 'Block matching "%s" not found (or not unique) in %s.', pattern, mdl);
end

function h = ab(mdl, lib, name, pos, varargin)       % add a library block
h = add_block(lib, [mdl '/' name], 'Position', pos, varargin{:});
end

function h = cp(mdl, srcH, name, pos)                 % copy a block of this model
h = add_block(getfullname(srcH), [mdl '/' name], 'Position', pos);
end

function sl(mdl, a, i, b, j)                          % signal line  a.out(i) -> b.in(j)
pa = get_param(a, 'PortHandles'); pb = get_param(b, 'PortHandles');
add_line(mdl, pa.Outport(i), pb.Inport(j), 'autorouting', 'smart');
end

function pc(mdl, a, sa, i, b, sb, j)                  % physical line  a.(L/R)Conn(i) -- b.(L/R)Conn(j)
pa = get_param(a, 'PortHandles'); pb = get_param(b, 'PortHandles');
fa = pa.([sa 'Conn']); fb = pb.([sb 'Conn']);
la = get_param(a, 'LineHandles'); la = la.([sa 'Conn']);
lb = get_param(b, 'LineHandles'); lb = lb.([sb 'Conn']);
if lb(j) < 0                       % second port free -> normal direction
    add_line(mdl, fa(i), fb(j), 'autorouting', 'smart');
elseif la(i) < 0                   % only the first port free -> reverse the direction
    add_line(mdl, fb(j), fa(i), 'autorouting', 'smart');
else
    error('Both ports already connected: %s and %s. Send this message.', ...
          get_param(a, 'Name'), get_param(b, 'Name'));
end
end
