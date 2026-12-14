function [t, S, I, R] = solveSIR(beta, gamma, S0, I0, tspan)
%SOLVESIR Solves the SIR model without any user interaction (testable).
%
%   dS/dt = -beta*S*I
%   dI/dt =  beta*S*I - gamma*I
%   R(t)  =  1 - S(t) - I(t)
%
%   Inputs (all numeric):
%     beta, gamma - scalars, strictly between 0 and 1
%     S0, I0      - scalars in (0, 1], with S0 + I0 <= 1 (R0 = 1 - S0 - I0)
%     tspan       - [t_start t_end], t_start < t_end
%   Outputs (column vectors of equal length): t, S, I, R
%
%   Throws an error with identifier 'SIR:invalidInput' for invalid input.

    checkOpenUnit(beta,  'beta');
    checkOpenUnit(gamma, 'gamma');
    checkHalfOpenUnit(S0, 'S0');
    checkHalfOpenUnit(I0, 'I0');
    if S0 + I0 > 1 + 1e-12
        error('SIR:invalidInput', 'S0 + I0 must not exceed 1.');
    end
    if ~isnumeric(tspan) || numel(tspan) ~= 2 || any(~isfinite(tspan(:)))
        error('SIR:invalidInput', 'tspan must contain exactly two finite numbers.');
    end
    if tspan(1) >= tspan(2)
        error('SIR:invalidInput', 'tspan(1) must be lesser than tspan(2).');
    end

    y0 = [S0; I0];
    opts = odeset('RelTol', 1e-8, 'AbsTol', 1e-10);
    [t, y] = ode45(@(t, A) sirOde(t, A, beta, gamma), [tspan(1), tspan(2)], y0, opts);
    S = y(:, 1);
    I = y(:, 2);
    R = 1 - S - I;
end

function dAdt = sirOde(~, A, beta, gamma)
    dAdt = zeros(2, 1);
    dAdt(1) = -beta*A(1)*A(2);
    dAdt(2) =  beta*A(1)*A(2) - gamma*A(2);
end

function checkOpenUnit(x, name)
    if ~isnumeric(x) || ~isscalar(x) || ~isfinite(x) || ~(0 < x && x < 1)
        error('SIR:invalidInput', '%s must be a single number strictly between 0 and 1.', name);
    end
end

function checkHalfOpenUnit(x, name)
    if ~isnumeric(x) || ~isscalar(x) || ~isfinite(x) || ~(0 <= x && x <= 1)
        error('SIR:invalidInput', '%s must be a single number in (0, 1].', name);
    end
end
