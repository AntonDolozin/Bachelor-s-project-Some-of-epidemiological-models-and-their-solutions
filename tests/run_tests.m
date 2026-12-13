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

    % ---------------- SIR ----------------
    results = check(results, 'SIR: S+I+R = 1 (conservation)', @() sir_conservation());
    results = check(results, 'SIR: S decreasing, S,I,R within [0,1]', @() sir_monotone());
    results = check(results, 'SIR: I peaks where S = gamma/beta', @() sir_peak());
    results = check(results, 'SIR: final size relation', @() sir_final_size());
    results = check(results, 'SIR: beta<gamma, no epidemic (I decreases)', @() sir_no_epidemic());
    results = check(results, 'SIR: invalid input is rejected', @() sir_invalid());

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
    id = 'SIS:invalidInput';
    mustError(@() solveSIS(0,   0.2, 0.1, [0 10]), id);   % beta = 0
    mustError(@() solveSIS(1,   0.2, 0.1, [0 10]), id);   % beta = 1
    mustError(@() solveSIS(0.5, -0.1, 0.1, [0 10]), id);  % gamma < 0
    mustError(@() solveSIS(0.5, 1.5, 0.1, [0 10]), id);   % gamma > 1
    mustError(@() solveSIS(0.5, 0.2, 0,   [0 10]), id);   % I0 = 0
    mustError(@() solveSIS(0.5, 0.2, 1,   [0 10]), id);   % I0 = 1
    mustError(@() solveSIS([], 0.2, 0.1,  [0 10]), id);   % empty
    mustError(@() solveSIS(NaN, 0.2, 0.1, [0 10]), id);   % NaN
    mustError(@() solveSIS('a', 0.2, 0.1, [0 10]), id);   % not a number
    mustError(@() solveSIS(0.5, 0.2, 0.1, 5), id);        % one number
    mustError(@() solveSIS(0.5, 0.2, 0.1, [0 10 20]), id);% three numbers
    mustError(@() solveSIS(0.5, 0.2, 0.1, [10 0]), id);   % reversed
    mustError(@() solveSIS(0.5, 0.2, 0.1, [5 5]), id);    % empty interval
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
    id = 'SIR:invalidInput';
    mustError(@() solveSIR(0,   0.2, 0.9, 0.1, [0 10]), id);   % beta = 0
    mustError(@() solveSIR(0.5, 1,   0.9, 0.1, [0 10]), id);   % gamma = 1
    mustError(@() solveSIR(0.5, 0.2, 0,   0.1, [0 10]), id);   % S0 = 0
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0,   [0 10]), id);   % I0 = 0
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.5, [0 10]), id);   % S0+I0 > 1
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.1, [10 0]), id);   % reversed span
    mustError(@() solveSIR(0.5, 0.2, 0.9, 0.1, 5), id);        % one number
    mustError(@() solveSIR('a', 0.2, 0.9, 0.1, [0 10]), id);   % not a number
end
