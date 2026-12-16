function run_tests()
%RUN_TESTS Automated tests for solveSIS and solveSIR (MATLAB and Octave).
%   Run from anywhere:  run_tests
%   Every check prints PASS/FAIL; an error is thrown at the end if any failed.

    here = fileparts(mfilename('fullpath'));
    root = fileparts(here);
    addpath(fullfile(root, 'sis', 'src'));
    addpath(fullfile(root, 'sir', 'src'));

    results = {};   % {name, ok, message}

    % ---------------- SIS ----------------
    results = check(results, 'SIS: S+I = 1 (conservation)', @() sis_conservation());
    results = check(results, 'SIS: S, I stay within [0,1]', @() sis_bounds());
    results = check(results, 'SIS: beta>gamma converges to 1-gamma/beta', @() sis_endemic());
    results = check(results, 'SIS: beta<gamma, infection dies out', @() sis_dieout());
    results = check(results, 'SIS: matches analytical logistic solution', @() sis_analytic());
    results = check(results, 'SIS: beta=gamma matches I0/(1+beta*I0*t)', @() sis_critical());
    results = check(results, 'SIS: output vectors have equal length', @() sis_sizes());
    results = check(results, 'SIS: invalid input is rejected', @() sis_invalid());
    results = check(results, 'SIS: boundary values 0 and 1 are accepted', @() sis_edge());

    % ---------------- SIR ----------------
    results = check(results, 'SIR: S+I+R = 1 (conservation)', @() sir_conservation());
    results = check(results, 'SIR: S decreasing, S,I,R within [0,1]', @() sir_monotone());
    results = check(results, 'SIR: I peaks where S = gamma/beta', @() sir_peak());
    results = check(results, 'SIR: final size relation', @() sir_final_size());
    results = check(results, 'SIR: beta<gamma, no epidemic (I decreases)', @() sir_no_epidemic());
    results = check(results, 'SIR: invalid input is rejected', @() sir_invalid());
    results = check(results, 'SIR: boundary values 0 and 1 are accepted', @() sir_edge());

    % ---------------- phase portrait (sir/src/main.m, GitHub issue #3) ----------------
    results = check(results, 'Phase portrait: trajectories I(S) follow the invariant (all S0,I0 from consts.m)', @() phase_invariant());
    results = check(results, 'Phase portrait: trajectories stay in the triangle S+I<=1', @() phase_triangle());
    results = check(results, 'Phase portrait: I grows only if S0 > gamma/beta (threshold line)', @() phase_threshold());
    results = check(results, 'Phase portrait: direction field is a unit vector, NaN only on I=0 or outside the triangle', @() phase_field());

    nfail = 0;
    for k = 1:size(results, 1)
        if results{k, 2}
            fprintf('PASS  %s\n', results{k, 1});
        else
            nfail = nfail + 1;
            fprintf('FAIL  %s  -> %s\n', results{k, 1}, results{k, 3});
        end
    end
    fprintf('\n%d tests, %d passed, %d failed\n', size(results, 1), size(results, 1) - nfail, nfail);
    if nfail > 0
        error('run_tests:failed', '%d test(s) failed.', nfail);
    end
end

% ===== helpers =====
function results = check(results, name, fh)
    try
        fh();
        results(end+1, :) = {name, true, ''};
    catch err
        results(end+1, :) = {name, false, err.message};
    end
end

function mustError(fh, id)
    try
        fh();
    catch err
        if ~strcmp(err.identifier, id)
            error('wrong error id: %s (expected %s)', err.identifier, id);
        end
        return;
    end
    error('no error was thrown');
end

% ===== SIS tests =====
function sis_conservation()
    for p = [0.5 0.2 0.01; 0.2 0.5 0.3; 0.3 0.3 0.1; 0.9 0.1 0.001]'
        [~, S, I] = solveSIS(p(1), p(2), p(3), [0 200]);
        assert(max(abs(S + I - 1)) < 1e-9, 'S+I deviates from 1');
    end
end

function sis_bounds()
    [~, S, I] = solveSIS(0.7, 0.2, 0.05, [0 100]);
    assert(all(S >= -1e-9) && all(S <= 1 + 1e-9), 'S out of [0,1]');
    assert(all(I >= -1e-9) && all(I <= 1 + 1e-9), 'I out of [0,1]');
end

function sis_endemic()
    [~, ~, I] = solveSIS(0.5, 0.2, 0.01, [0 500]);
    assert(abs(I(end) - (1 - 0.2/0.5)) < 1e-4, 'I(end) is not 1-gamma/beta');
    [~, ~, I] = solveSIS(0.23, 0.13, 0.55, [0 500]);
    assert(abs(I(end) - (1 - 0.13/0.23)) < 1e-4, 'I(end) is not 1-gamma/beta');
end

function sis_dieout()
    [~, ~, I] = solveSIS(0.2, 0.5, 0.3, [0 200]);
    assert(I(end) < 1e-6, 'infection did not die out');
    assert(all(diff(I) <= 1e-8), 'I is not decreasing');
end

function sis_analytic()
    b = 0.5; g = 0.2; I0 = 0.01;
    [t, ~, I] = solveSIS(b, g, I0, [0 60]);
    r = b - g; K = 1 - g/b;
    Iex = K ./ (1 + ((K - I0)/I0) .* exp(-r*t));
    assert(max(abs(I - Iex)) < 1e-6, 'differs from analytical solution');
end

function sis_critical()
    b = 0.3; I0 = 0.1;
    [t, ~, I] = solveSIS(b, b, I0, [0 100]);
    Iex = I0 ./ (1 + b*I0*t);
    assert(max(abs(I - Iex)) < 1e-6, 'critical case differs from analytical solution');
end

function sis_sizes()
    [t, S, I] = solveSIS(0.5, 0.2, 0.1, [0 10]);
    assert(numel(t) == numel(S) && numel(S) == numel(I) && numel(t) > 2, 'sizes differ');
    assert(abs(t(1)) < 1e-12 && abs(t(end) - 10) < 1e-9, 'time span not respected');
end

function sis_invalid()
    % Contract: beta, gamma, I0 are numbers in the CLOSED interval [0,1]
    id = 'SIS:invalidInput';
    mustError(@() solveSIS(-0.1, 0.2, 0.1, [0 10]), id);  % beta < 0
    mustError(@() solveSIS(1.1,  0.2, 0.1, [0 10]), id);  % beta > 1
    mustError(@() solveSIS(0.5, -0.1, 0.1, [0 10]), id);  % gamma < 0
    mustError(@() solveSIS(0.5, 1.5, 0.1, [0 10]), id);   % gamma > 1
    mustError(@() solveSIS(0.5, 0.2, -0.1, [0 10]), id);  % I0 < 0
    mustError(@() solveSIS(0.5, 0.2, 1.5,  [0 10]), id);  % I0 > 1
    mustError(@() solveSIS([], 0.2, 0.1,  [0 10]), id);   % empty
    mustError(@() solveSIS(NaN, 0.2, 0.1, [0 10]), id);   % NaN
    mustError(@() solveSIS('a', 0.2, 0.1, [0 10]), id);   % not a number
    mustError(@() solveSIS(0.5, 0.2, 0.1, 5), id);        % one number
    mustError(@() solveSIS(0.5, 0.2, 0.1, [0 10 20]), id);% three numbers
    mustError(@() solveSIS(0.5, 0.2, 0.1, [10 0]), id);   % reversed
    mustError(@() solveSIS(0.5, 0.2, 0.1, [5 5]), id);    % empty interval
end

function sis_edge()
    % beta = 0: no new infections, I decays as I0*exp(-gamma*t)
    [t, S, I] = solveSIS(0, 0.2, 0.1, [0 10]);
    assert(abs(I(end) - 0.1*exp(-0.2*10)) < 1e-6, 'beta=0: I does not decay exponentially');
    assert(max(abs(S + I - 1)) < 1e-9, 'beta=0: S+I deviates from 1');
    % I0 = 0: nobody is infected, nothing happens
    [~, S, I] = solveSIS(0.5, 0.2, 0, [0 10]);
    assert(all(abs(I) < 1e-12) && all(abs(S - 1) < 1e-12), 'I0=0: state should stay (S=1, I=0)');
    % boundary 1 is accepted
    [~, S, I] = solveSIS(1, 1, 1, [0 10]);
    assert(max(abs(S + I - 1)) < 1e-9, 'boundary 1: S+I deviates from 1');
end

% ===== SIR tests =====
function sir_conservation()
    [~, S, I, R] = solveSIR(0.5, 0.2, 0.99, 0.01, [0 200]);
    assert(max(abs(S + I + R - 1)) < 1e-9, 'S+I+R deviates from 1');
end

function sir_monotone()
    [~, S, I, R] = solveSIR(0.5, 0.2, 0.99, 0.01, [0 200]);
    assert(all(diff(S) <= 1e-8), 'S is not decreasing');
    assert(all(diff(R) >= -1e-8), 'R is not increasing');
    assert(all([S; I; R] >= -1e-9) && all([S; I; R] <= 1 + 1e-9), 'values out of [0,1]');
end

function sir_peak()
    b = 0.5; g = 0.2;
    [~, S, I] = solveSIR(b, g, 0.99, 0.01, [0 200]);
    [~, k] = max(I);
    assert(abs(S(k) - g/b) < 1e-2, 'S at the peak of I is not gamma/beta');
end

function sir_final_size()
    b = 0.5; g = 0.2; S0 = 0.99; I0 = 0.01;
    [~, S, I] = solveSIR(b, g, S0, I0, [0 400]);
    assert(I(end) < 1e-6, 'epidemic has not finished');
    Sinf = S(end);
    % invariant: I + S - (gamma/beta)*ln(S) = const
    lhs = Sinf - (g/b)*log(Sinf);
    rhs = I0 + S0 - (g/b)*log(S0);
    assert(abs(lhs - rhs) < 1e-6, 'final size relation violated');
end

function sir_no_epidemic()
    [~, ~, I] = solveSIR(0.2, 0.5, 0.9, 0.1, [0 100]);
    assert(all(diff(I) <= 1e-8), 'I is not decreasing for beta<gamma');
end

function sir_invalid()
    % Contract (current solveSIR): beta, gamma strictly in (0,1); S0, I0 in [0,1]; S0 + I0 <= 1
    id = 'SIR:invalidInput';
    mustError(@() solveSIR(-0.1, 0.2, 0.9, 0.1, [0 10]), id);  % beta < 0
    mustError(@() solveSIR(0.5, 1.5, 0.9, 0.1, [0 10]), id);   % gamma > 1
    mustError(@() solveSIR(0.5, 0.2, -0.1, 0.1, [0 10]), id);  % S0 < 0
    mustError(@() solveSIR(0.5, 0.2, 0.9, -0.1, [0 10]), id);  % I0 < 0
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.5, [0 10]), id);   % S0+I0 > 1
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.1, [10 0]), id);   % reversed span
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.1, 5), id);        % one number
    mustError(@() solveSIR('a', 0.2, 0.9, 0.1, [0 10]), id);   % not a number
    mustError(@() solveSIR(NaN, 0.2, 0.9, 0.1, [0 10]), id);   % NaN
end

function sir_edge()
    % I0 = 0: no epidemic, state stays constant
    [~, S, I, R] = solveSIR(0.5, 0.2, 1, 0, [0 10]);
    assert(all(abs(I) < 1e-12) && all(abs(S - 1) < 1e-12) && all(abs(R) < 1e-12), 'I0=0: state should stay constant');
    % S0 = 0 and I0 = 0: everybody recovered
    [~, S, I, R] = solveSIR(0.5, 0.2, 0, 0, [0 10]);
    assert(all(abs(R - 1) < 1e-9), 'S0=I0=0: R should be 1');
end

% ===== phase portrait tests =====
% The same initial conditions as in sir/src/consts.m:
%   PHASE_PORTRAIT_S0 = 0.15; PHASE_PORTRAIT_STEP = 0.15; PHASE_PORTRAIT_I0 = [0.001 0.05 0.15 0.3]
% and several (beta, gamma): R0>1, R0<1, R0=1, strong epidemic.
function pairs = phase_cases()
    pairs = [];
    for s0 = 0.15:0.15:1
        for i0 = [0.001, 0.05, 0.15, 0.3]
            if s0 + i0 <= 1
                pairs(end+1, :) = [s0, i0]; %#ok<AGROW>
            end
        end
    end
end

function bg = phase_params()
    bg = [0.5 0.2; 0.2 0.5; 0.3 0.3; 0.9 0.1; 0.0868 0.0099];
end

function phase_invariant()
    P = phase_cases(); BG = phase_params();
    for b = 1:size(BG, 1)
        beta = BG(b, 1); gamma = BG(b, 2);
        for k = 1:size(P, 1)
            [~, S, I] = solveSIR(beta, gamma, P(k, 1), P(k, 2), [0 400]);
            assert(all(S > 0), 'S reached 0');
            inv = I + S - (gamma/beta)*log(S);          % constant along a trajectory
            assert(max(abs(inv - inv(1))) < 1e-5, ...
                sprintf('invariant violated for beta=%g gamma=%g S0=%g I0=%g', beta, gamma, P(k, 1), P(k, 2)));
        end
    end
end

function phase_triangle()
    P = phase_cases(); BG = phase_params();
    for b = 1:size(BG, 1)
        for k = 1:size(P, 1)
            [~, S, I, R] = solveSIR(BG(b, 1), BG(b, 2), P(k, 1), P(k, 2), [0 400]);
            assert(all(S >= -1e-9) && all(I >= -1e-9) && all(S + I <= 1 + 1e-9), ...
                sprintf('left the triangle: beta=%g gamma=%g S0=%g I0=%g', BG(b, 1), BG(b, 2), P(k, 1), P(k, 2)));
            assert(all(R >= -1e-9), 'R is negative');
        end
    end
end

function phase_threshold()
    P = phase_cases(); BG = phase_params();
    for b = 1:size(BG, 1)
        beta = BG(b, 1); gamma = BG(b, 2);
        for k = 1:size(P, 1)
            s0 = P(k, 1); i0 = P(k, 2);
            [~, ~, I] = solveSIR(beta, gamma, s0, i0, [0 400]);
            if s0 < gamma/beta - 1e-3
                assert(all(diff(I) <= 1e-8), sprintf('I grows below the threshold: beta=%g gamma=%g S0=%g', beta, gamma, s0));
            elseif s0 > gamma/beta + 1e-3
                assert(max(I) > i0 + 1e-6, sprintf('I does not grow above the threshold: beta=%g gamma=%g S0=%g', beta, gamma, s0));
            end
        end
    end
end

function phase_field()
    % same construction as in sir/src/main.m (NUMBER_OF_STEPS = 20)
    beta = 0.5; gamma = 0.2;
    [Sg, Ig] = meshgrid(linspace(0, 1, 20), linspace(0, 1, 20));
    ds = -beta .* Sg .* Ig;
    dI = beta .* Sg .* Ig - gamma .* Ig;
    outside = (Sg + Ig) > 1;
    ds(outside) = NaN; dI(outside) = NaN;
    mag = sqrt(ds.^2 + dI.^2);
    dsn = ds ./ mag; dIn = dI ./ mag;
    valid = ~outside & Ig > 0;
    assert(all(abs(sqrt(dsn(valid).^2 + dIn(valid).^2) - 1) < 1e-12), 'vectors are not of unit length');
    assert(all(isnan(dsn(~outside & Ig == 0))), 'on I=0 the field should be NaN (0/0)');
    assert(all(isnan(dsn(outside))), 'outside the triangle the field should be NaN');
end
