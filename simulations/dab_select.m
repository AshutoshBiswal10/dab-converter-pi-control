function dab_select(mdl, test_id)
%DAB_SELECT  Choose the test in dab_cl_improved_100kHz.
%   dab_select('dab_cl_improved_100kHz', 1)
%   test_id : 0 open loop (phi = 30 deg)
%             1 reference 400 -> 500 -> 400 V
%             2 input voltage 800 -> 900 -> 800 V
%             3 load 80 -> 100 -> 80 ohm
%   Steps at t = 0.1 s, return at t = 0.2 s.

load_system(mdl);
b = @(n) [mdl '/' n];
set_param(b('closed_loop'), 'Value', num2str(double(test_id ~= 0)));
set_param(b('dVref'),       'Gain',  num2str(100*(test_id == 1)));
set_param(b('vin_step'),    'Gain',  num2str(double(test_id == 2)));
set_param(b('load_step'),   'Gain',  num2str(double(test_id == 3)));
fprintf('%s: test %d\n', mdl, test_id);
end
