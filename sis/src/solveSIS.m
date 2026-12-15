function [t, S, I] = solveSIS(beta, gamma, I0, tspan)
%SOLVESIS Solves the SIS model without any user interaction (testable).
%
%   dS/dt = -beta*S*I + gamma*I
%   dI/dt =  beta*S*I - gamma*I,    S(0) = 1 - I0,  I(0) = I0
%
%   Inputs (all numeric):
%     beta, gamma - scalars, strictly between 0 and 1
%     I0          - scalar, strictly between 0 and 1
%     tspan       - [t_start t_end], t_start < t_end
%   Outputs (column vectors of equal length):
%     t, S(t), I(t)  (S + I = 1 for all t)
%
%   Throws an error with identifier 'SIS:invalidInput' for invalid input.

    checkOpenUnit(beta,  'beta');
    checkOpenUnit(gamma, 'gamma');
    checkOpenUnit(I0,    'I0');
    if ~isnumeric(tspan) || numel(tspan) ~= 2 || any(~isfinite(tspan(:)))
        error('SIS:invalidInput', 'tspan must contain exactly two finite numbers.');
    end
    if tspan(1) >= tspan(2)
        error('SIS:invalidInput', 'tspan(1) must be lesser than tspan(2).');
    end

    y0 = [1 - I0; I0];
    opts = odeset('RelTol', 1e-8, 'AbsTol', 1e-10);
    [t, y] = ode45(@(t, A) sisOde(t, A, beta, gamma), [tspan(1), tspan(2)], y0, opts);
    S = y(:, 1);
    I = y(:, 2);
end

function dAdt = sisOde(~, A, beta, gamma)
    dAdt = zeros(2, 1);
    dAdt(1) = -beta*A(1)*A(2) + gamma*A(2);
    dAdt(2) =  beta*A(1)*A(2) - gamma*A(2);
end

function checkOpenUnit(x, name)
    if ~isnumeric(x) || ~isscalar(x) || ~isfinite(x) || ~(0 <= x && x <= 1)
        error('SIS:invalidInput', '%s must be a single number strictly between 0 and 1.', name);
    end
end
