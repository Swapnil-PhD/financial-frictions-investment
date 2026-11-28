%% Dynamic investment model with adjustment and equity-issuance costs
% This program uses no Compustat or NBER-CES observations. It solves the
% calibrated model, obtains the stationary distribution, and creates a
% model-generated time series suitable for public distribution.

clear;
clc;
rng(8862, 'twister');

project_root = fileparts(fileparts(mfilename('fullpath')));
figure_dir = fullfile(project_root, 'figures');
data_dir = fullfile(project_root, 'data');

if ~exist(figure_dir, 'dir'), mkdir(figure_dir); end
if ~exist(data_dir, 'dir'), mkdir(data_dir); end

%% Calibration
par.alpha   = 0.70;
par.price   = 1.20;
par.delta   = 0.10;
par.r       = 0.04;
par.beta    = 1 / (1 + par.r);
par.rho     = 0.80;
par.sigma   = 0.20;
par.gamma_f = 0.00;
par.gamma_c = 0.05;
par.eta_0   = 0.08;
par.eta_1   = 0.028;

n_z = 11;
n_k = 100;
[z_grid, transition] = tauchen_grid(0, par.rho, par.sigma, n_z);

k_steady = ((par.alpha * (1 - par.gamma_f)) / ...
    (par.delta * (par.price + 0.5 * par.gamma_c * par.delta))) ...
    ^ (1 / (1 - par.alpha));
k_max = (exp(z_grid(end)) / par.price) * ...
    (par.alpha / (par.r + par.delta)) ^ (1 / (1 - par.alpha));
k_min = k_max * (1 - par.delta) ^ (n_k - 1);
k_grid = exp(linspace(log(k_min), log(k_max), n_k));

%% Value-function iteration
[value, policy_index] = solve_model(k_grid, z_grid, transition, par);
policy_capital = k_grid(policy_index);

mid_z = (n_z + 1) / 2;
fig = figure('Visible', 'off');
plot(k_grid, k_grid, 'k--', 'LineWidth', 1.0); hold on;
plot(k_grid, policy_capital(mid_z, :), 'LineWidth', 1.5);
xlabel('Capital at t'); ylabel('Capital at t+1');
legend('45-degree line', 'Policy at median productivity', 'Location', 'best');
title('Capital Policy Function'); grid on;
exportgraphics(fig, fullfile(figure_dir, 'policy_function.png'), 'Resolution', 180);
close(fig);

fig = figure('Visible', 'off');
plot(k_grid, value(mid_z, :), 'LineWidth', 1.5);
xlabel('Capital at t'); ylabel('Value');
title('Value Function at Median Productivity'); grid on;
exportgraphics(fig, fullfile(figure_dir, 'value_function.png'), 'Resolution', 180);
close(fig);

%% Stationary distribution
mu = stationary_distribution(policy_index, transition);

fig = figure('Visible', 'off');
plot(k_grid, mu(mid_z-1:mid_z+1, :)', 'LineWidth', 1.2);
xlabel('Capital'); ylabel('Probability mass');
legend('Productivity below median', 'Median productivity', ...
    'Productivity above median', 'Location', 'best');
title('Stationary Distribution over Capital'); grid on;
exportgraphics(fig, fullfile(figure_dir, 'ergodic_distribution.png'), ...
    'Resolution', 180);
close(fig);

%% Simulate the solved model
t_keep = 5000;
t_burn = 1000;
simulation = simulate_model(policy_index, k_grid, z_grid, transition, ...
    par, t_keep, t_burn, k_steady);

writetable(simulation, fullfile(data_dir, 'simulated_data.csv'));

plot_length = min(500, height(simulation));
series_to_plot = {
    'investment', 'Investment', 'investment_path.png';
    'capital', 'Capital', 'capital_path.png';
    'profit', 'Profit', 'profit_path.png'
};

for j = 1:size(series_to_plot, 1)
    variable = series_to_plot{j, 1};
    label = series_to_plot{j, 2};
    filename = series_to_plot{j, 3};
    fig = figure('Visible', 'off');
    plot(simulation.period(1:plot_length), ...
        simulation.(variable)(1:plot_length), 'LineWidth', 1.0);
    xlabel('Simulation period'); ylabel(label);
    title([label, ' Path']); grid on;
    exportgraphics(fig, fullfile(figure_dir, filename), 'Resolution', 180);
    close(fig);
end

model_moments = [mean(simulation.investment_rate), ...
    var(simulation.investment, 1), ...
    mean(simulation.distribution_capital_ratio)];

fprintf('Mean investment rate:       %10.6f\n', model_moments(1));
fprintf('Variance of investment:     %10.6f\n', model_moments(2));
fprintf('Mean distribution/capital:  %10.6f\n', model_moments(3));
fprintf('Simulation written to %s\n', ...
    fullfile(data_dir, 'simulated_data.csv'));

%% Local functions

function [value, policy_index] = solve_model(k_grid, z_grid, transition, par)
    n_z = numel(z_grid);
    n_k = numel(k_grid);
    value = zeros(n_z, n_k);
    policy_index = ones(n_z, n_k);
    tolerance = 1e-5;
    maximum_iterations = 1000;

    for iteration = 1:maximum_iterations
        expected_value = transition * value;
        updated_value = zeros(n_z, n_k);

        for iz = 1:n_z
            for ik = 1:n_k
                capital = k_grid(ik);
                investment = k_grid - (1 - par.delta) * capital;
                profit = exp(z_grid(iz)) * capital ^ par.alpha ...
                    - par.price * investment;
                adjustment = 0.5 * par.gamma_c ...
                    * (investment / capital) .^ 2 * capital;
                fixed_adjustment = par.gamma_f * (abs(investment) > 1e-12);
                dividend_before_issuance = profit - adjustment - fixed_adjustment;
                issuance = (par.eta_0 + par.eta_1 ...
                    * abs(dividend_before_issuance)) ...
                    .* (dividend_before_issuance < 0);
                current_return = dividend_before_issuance - issuance;
                choice_value = current_return ...
                    + par.beta * expected_value(iz, :);
                [updated_value(iz, ik), policy_index(iz, ik)] = ...
                    max(choice_value);
            end
        end

        distance = max(abs(updated_value - value), [], 'all');
        value = updated_value;
        if distance < tolerance
            fprintf('Value function converged after %d iterations.\n', iteration);
            return;
        end
    end

    warning('Value-function iteration reached the iteration limit.');
end

function mu = stationary_distribution(policy_index, transition)
    [n_z, n_k] = size(policy_index);
    mu = ones(n_z, n_k) / (n_z * n_k);
    tolerance = 1e-12;
    maximum_iterations = 10000;

    for iteration = 1:maximum_iterations
        updated_mu = zeros(n_z, n_k);
        for iz = 1:n_z
            for ik = 1:n_k
                next_k = policy_index(iz, ik);
                updated_mu(:, next_k) = updated_mu(:, next_k) ...
                    + mu(iz, ik) * transition(iz, :)';
            end
        end

        if max(abs(updated_mu - mu), [], 'all') < tolerance
            mu = updated_mu / sum(updated_mu, 'all');
            fprintf('Stationary distribution converged after %d iterations.\n', ...
                iteration);
            return;
        end
        mu = updated_mu;
    end

    mu = mu / sum(mu, 'all');
    warning('Stationary distribution reached the iteration limit.');
end

function output = simulate_model(policy_index, k_grid, z_grid, transition, ...
        par, t_keep, t_burn, k_steady)
    total_periods = t_keep + t_burn;
    n_z = numel(z_grid);
    productivity_index = zeros(total_periods, 1);
    capital_index = zeros(total_periods + 1, 1);
    productivity_index(1) = (n_z + 1) / 2;
    [~, capital_index(1)] = min(abs(k_grid - k_steady));

    for t = 2:total_periods
        probabilities = transition(productivity_index(t-1), :);
        productivity_index(t) = draw_discrete(probabilities);
    end

    capital = zeros(total_periods, 1);
    investment = zeros(total_periods, 1);
    investment_rate = zeros(total_periods, 1);
    profit = zeros(total_periods, 1);
    net_distribution = zeros(total_periods, 1);
    distribution_capital_ratio = zeros(total_periods, 1);

    for t = 1:total_periods
        iz = productivity_index(t);
        ik = capital_index(t);
        next_ik = policy_index(iz, ik);
        capital_index(t+1) = next_ik;

        capital(t) = k_grid(ik);
        next_capital = k_grid(next_ik);
        investment(t) = next_capital - (1 - par.delta) * capital(t);
        investment_rate(t) = investment(t) / capital(t);
        profit(t) = exp(z_grid(iz)) * capital(t) ^ par.alpha ...
            - par.price * investment(t);
        adjustment = 0.5 * par.gamma_c * investment_rate(t) ^ 2 * capital(t);
        dividend_before_issuance = profit(t) - adjustment;
        issuance = (par.eta_0 + par.eta_1 * abs(dividend_before_issuance)) ...
            * (dividend_before_issuance < 0);
        net_distribution(t) = dividend_before_issuance - issuance;
        distribution_capital_ratio(t) = net_distribution(t) / capital(t);
    end

    keep = (t_burn + 1):total_periods;
    output = table((1:t_keep)', z_grid(productivity_index(keep))', ...
        capital(keep), investment(keep), investment_rate(keep), ...
        profit(keep), net_distribution(keep), ...
        distribution_capital_ratio(keep), ...
        'VariableNames', {'period', 'productivity', 'capital', 'investment', ...
        'investment_rate', 'profit', 'net_distribution', ...
        'distribution_capital_ratio'});
end

function state = draw_discrete(probabilities)
    cumulative = cumsum(probabilities);
    state = find(rand <= cumulative, 1, 'first');
    if isempty(state), state = numel(probabilities); end
end

function [grid, transition] = tauchen_grid(constant, rho, sigma_u, n)
    half_width = (n - 1) / 2;
    stationary_sd = sigma_u / sqrt(1 - rho ^ 2);
    grid = linspace(constant - half_width * stationary_sd, ...
        constant + half_width * stationary_sd, n);
    step = grid(2) - grid(1);
    transition = zeros(n, n);

    normal_cdf = @(x) 0.5 * (1 + erf(x / (sigma_u * sqrt(2))));
    for i = 1:n
        transition(i, 1) = normal_cdf(grid(1) - rho * grid(i) + step / 2);
        transition(i, n) = 1 ...
            - normal_cdf(grid(n) - rho * grid(i) - step / 2);
        for j = 2:(n - 1)
            upper = grid(j) - rho * grid(i) + step / 2;
            lower = grid(j) - rho * grid(i) - step / 2;
            transition(i, j) = normal_cdf(upper) - normal_cdf(lower);
        end
    end
end
