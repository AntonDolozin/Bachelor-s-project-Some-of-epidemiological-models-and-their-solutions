

%Demo for academic advisor;
%The defined structure will be used later in parser file (if possible)

clc; 
clear;
close all;


load("consts.mat")


%Request the setting as a parameter
isCovid = false;
isEbola = false;
isSars = false;
isHiv = false;

title_postfix ="";

infection = input("Enter an infection for SIR model:\n", "s");
infection = lower(infection);
assert(ismember(infection, INFECTIONS));

historical = false;


while true
    res = input("Enter 'yes' if you want to use historical parameters for simulation, no if otherwise: \n", "s");
    res = lower(res);
    if strcmp(res, 'yes')
        historical = true;
        break;
    elseif strcmp(res, 'no')
        break;
    else
        msgbox("Invalid answer. Enter 'yes' or 'no'.");
    end

end





%Read the datasets
if strcmp(infection, 'ebola')
    isEbola = true;
elseif strcmp(infection, 'covid')
    isCovid = true;
   
elseif strcmp(infection, 'sars')
   
    isSars =true;
end

title_postfix = POSTFIX(infection);

if isEbola

    %Filtering out the countries. Real constants beta and gamma are
    %available only for Liberia, Guinea ans Sierra Leone.
 
   ebola_data = readtable("data/ebola/ebola_2014_2016_clean.csv");
   idxs = ismember(ebola_data.Country, ACCEPTABLE_COUNTRIES_EBOLA);
   ebola_data =ebola_data(idxs, :);
  

elseif isCovid
    covid_data_weekly = readtable("data/covid/paramsWeekly.csv");
    covid_data_gamma = readtable("data/covid/params.csv");
    covid_data = readtable("data/covid/covid_19_data.csv");
    covid_data.Country(strcmp('Mainland China', covid_data_weekly.Country)) = cellstr('China');
  

    covid_data_weekly.Country(strcmp('Czechia', covid_data_weekly.Country)) = cellstr('Czech Republic');
     covid_data_weekly.Country(strcmp('Korea,_South', covid_data_weekly.Country)) = cellstr("South Korea");
     covid_data_weekly.Country(strcmp('United_Kingdom', covid_data_weekly.Country)) = cellstr("UK");
     covid_data_weekly.Country(strcmp('Taiwan#', covid_data_weekly.Country)) = cellstr("Taiwan");
      covid_data_weekly.Country(strcmp("Cote_d'Ivoire", covid_data_weekly.Country)) = cellstr("Ivory Coast");
       covid_data_gamma.Country(strcmp('Czechia', covid_data_gamma.Country)) = cellstr('Czech Republic');
       covid_data_gamma.Country(strcmp('Korea,_South', covid_data_gamma.Country)) = cellstr("South Korea");
       covid_data_gamma.Country(strcmp('United_Kingdom', covid_data_gamma.Country)) = cellstr("UK");
       covid_data_gamma.Country(strcmp('Taiwan#', covid_data_weekly.Country)) = cellstr("Taiwan");
       covid_data_gamma.Country(strcmp("Cote_d'Ivoire", covid_data_gamma.Country)) = cellstr("Ivory Coast");
       covid_data_gamma.Country(contains(covid_data_gamma.Country, "_")) = cellstr(strrep(covid_data_gamma.Country(contains(covid_data_gamma.Country, "_")), "_", " "));

      covid_data_weekly(strcmp("Western Sahara", covid_data_weekly.Country), :) = [];
      covid_data_gamma(strcmp("Western Sahara", covid_data_gamma.Country), :) = [];

      





elseif isSars
    sars_data = readtable("data/sars/sars_2003_complete_dataset_clean.csv");
    pop_data = readtable("data/population/pop.csv");
end






%Find the available countries
if isCovid
 countries = unique(covid_data_weekly.Country);


%Getting the country from the user. For covid dataset specifically:
 country = input("Enter the country for modelling: \n", "s");
 country(1) = upper(country(1));
 assert(ismember({country}, countries), "Enter a valid country.");

%Removing all of the rows from dataset that do not belong to a given
%country.
 mask = strcmp(covid_data_weekly.Country, country);
 covid_data_weekly =covid_data_weekly(mask, :);

%Getting gamma for dataset.
 mask = strcmp(covid_data_gamma.Country, country);
 covid_data_gamma = covid_data_gamma(mask, :);

 mask= strcmp(covid_data.Country_Region, country);
 covid_data=covid_data(mask, :);


if historical
  if eval_height(covid_data_gamma.Province)
      gamma_used = covid_data_gamma.Gamma(covid_data_gamma.TotalPopulation == max(covid_data_gamma.TotalPopulation));
      beta_used = covid_data_gamma.RecentBeta(covid_data_gamma.TotalPopulation == max(covid_data_gamma.TotalPopulation));
  else
   gamma_used = covid_data_gamma.Gamma;
   beta_used = covid_data_gamma.RecentBeta;
  end
end
 if eval_height(covid_data_gamma.Province)
     N = sum(covid_data_gamma.TotalPopulation);
 else
   N = covid_data_gamma.TotalPopulation;
 end

elseif isEbola


    countries = unique(ebola_data.Country);
    country = input("Enter the country for modelling: \n", "s");
    country(1) = upper(country(1));
    assert(ismember({country}, countries), "Enter a valid country.");
    mask= strcmp(ebola_data.Country, country);
    ebola_data=ebola_data(mask, :);
     N = N_EBOLA(country);

    
elseif isSars
    countries = unique(sars_data.Country);
    country = input("Enter the country for modelling: \n", "s");
    country(1) = upper(country(1));
    assert(ismember({country}, countries), "Enter a valid country.");
    mask= strcmp(sars_data.Country, country);
    sars_data=sars_data(mask, :);

    %Population from 2003 census data. The table have not been normalized
    %yet, that is why it has such an esoteric name.

    pop_data = pop_data(string(pop_data.Var1) == country, :);
    N = pop_data.Var48;
end














%Functions for infected persons I(t), recovered persons R(t) and susceptible ones S(t) are combined
%in one vector A.
% A(1) is S(t) while A(2) is I(t). Values of R(t) are calculated from
% relationship 1 - I(t) - S(t)
%b is beta, gamma is gamma.
  


%initial conditions 
results_table = table();
time_span = input('Enter a timespan (two values): \n', 's');

%Functionality from the SIS model. This demo uses real data for gamma, beta
%and initial conditions.

if ~historical
 b = input('Enter beta parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
 g = input('Enter gamma parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
 I0 = input('Enter initial condition for function of infected I(t) (between 0 and 1): \n', 's');
 S0 = input('Enter initial condition for function of susceptible S(t) (between 0 and 1): \n', 's');
 I0  = sscanf(I0, '%f');
 assert(isscalar(I0), 'Initial condition must be a single number.');
 assert((0<I0) &&(I0<=1), 'Initial condition must be between 0 and 1.');
 S0 = sscanf(S0, '%f');
 assert(isscalar(S0), 'Initial condition must be a single number.');
 assert((0<S0) &&(S0<=1), 'Initial condition must be between 0 and 1.');
 beta_used = sscanf(b, '%f');
 assert(isscalar(beta_used), 'Beta must be a single number.');
 assert((0<beta_used)&&(beta_used<1), 'Beta must be between 0 and 1.');
 gamma_used = sscanf(g, '%f');
 assert(isscalar(gamma_used), 'Beta must be a single number.');
 assert((0<gamma_used) &&(gamma_used<1), 'Gamma must be between 0 and 1.');
end

if isCovid
    cleaned_dates = unique(covid_data.ObservationDate);
elseif isEbola
    cleaned_dates = unique(ebola_data.Date);
elseif isSars
    cleaned_dates = unique(sars_data.Date);

end
 
time = zeros(2, 1);
tmp = sscanf(time_span, '%f,%f');



time(1) = tmp(1);
time(2) = tmp(2);
assert(~isnan(time(1)), "Starting date should be valid (not NaN");
assert(isfinite(time(1)), "Starting date cannot be infinite.")
assert(time(1) >=0, 'Time span must be greater than or equal to zero.');
assert(time(1) <= height(cleaned_dates), "Starting date cannot exceed the latest observation.")

assert(floor(time(1)) == time(1), "Starting date should be an integer.");

assert(time(1)<time(2), 'Lower boundary of time span should be lesser than upper boundary.')


if historical
 if isCovid
  starting_date = cleaned_dates(time(1));
 
   R0 = ((sum(covid_data.Deaths(covid_data.ObservationDate ==starting_date))) + sum(covid_data.Recovered(covid_data.ObservationDate==starting_date)))/N;
   I0 = sum(covid_data.Confirmed(covid_data.ObservationDate==starting_date))/N -R0;
  S0 = 1- I0 - R0;
 elseif isSars
     starting_date = cleaned_dates(time(1));
     R0 = (sars_data.NumberRecovered(sars_data.Date == starting_date) + sars_data.NumberOfDeaths(sars_data.Date==starting_date))/N;
     S0 = (N - sars_data.CumulativeNumberOfCase_s_(time(1)))/N;
     I0 = (sars_data.CumulativeNumberOfCase_s_(time(1)))/N -R0;
     beta_used = BETA_SARS;
     gamma_used= GAMMA_SARS;

 elseif isEbola
     beta_used = BETA_EBOLA(country);
     gamma_used = GAMMA_EBOLA(country);
     starting_date= cleaned_dates(time(1));
     S0 = (N - sum(ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(ebola_data.Date==starting_date)))/N;
     reverse_gamma = ceil(1/gamma_used);
     if time(1) <=reverse_gamma
        %The data on removed patients was not updated regularly.
        %So, the best one can do is to treat cumulative deaths as R0 at
        %early dates.

        %Else, R can be approximated as R(t) = C(t-tau), where tau =1/gamma
        %and C(t) - cumulative cases.

         R0 = sum(ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedDeaths(ebola_data.Date==starting_date))/N;
     else
         previous_date = starting_date - days(reverse_gamma);
         R0 = (sum((ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(ebola_data.Date==starting_date))) -sum(ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(ebola_data.Date==(previous_date))))/N;
     end
     I0 = sum((ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(ebola_data.Date==starting_date)))/N - R0;
 end

end
y0= zeros(2, 1);
y0(1) = S0;
y0(2) = I0;


%Refactoring
[t, S, I, R] = solveSIR(beta_used, gamma_used, S0, I0, time);


%Function for recovered or dead R(t) can be calculated much more simply:
%R(t) = 1 - S(t) - I(t);
%For illustrative purposes, R(t) is calculated numerically

ds = diff(S)./diff(t);
dI = diff(I)./diff(t);
dR = diff(R)./diff(t);


dr_res = table();
dr_res = addvars(dr_res, ds);
dr_res = addvars(dr_res, dR);
dr_res = addvars(dr_res, dI);
t_temp = t;
t = t(2:end);
dr_res = addvars(dr_res, t);
t=t_temp;







%Adding respective columns with results to table
if historical
 step = (time(2)-time(1))/length(t);
 forecast_date = starting_date + days(t-t(1));
 results_table = addvars(results_table, forecast_date);
 forecast_date_temp = forecast_date;
 forecast_date = forecast_date(2:end);
 dr_res = addvars(dr_res, forecast_date);
 forecast_date= forecast_date_temp;

end
 
results_table= addvars(results_table, t);
results_table= addvars(results_table, S);
results_table = addvars(results_table, I);
results_table = addvars(results_table, R);


%I(t) peaks when S(t) = gamma/beta.
%Since the system of ODEs is solved numerically, S might take a value not exactly gamma/beta, but one close
%to it.

[I_max, max_idx] = max(I);







%Opening figure for plots 
main_figure =figure("Name", "Model and real data");
picture_width = 20;
height_ratio =0.65;
subplot(2, 1, 1)

set(main_figure,'Units','centimeters','Position',[3 3 picture_width height_ratio*picture_width]);
pos = get(main_figure,'Position');
set(findall(main_figure, '-property', 'Interpreter'), 'Interpreter', 'latex');
set(findall(main_figure, '-property', 'TickLabelInterpreter'), 'TickLabelInterpreter', 'latex');
set(findall(main_figure, '-property', 'Box'), 'Box', 'off');
set(main_figure,'PaperPositionMode','Auto','PaperUnits','centimeters','PaperSize',[pos(3), pos(4)]);
hold on;
sPlot =plot(t, S);
iPlot = plot(t, I);
rPlot = plot(t, R);

MaxPlot = plot(t(max_idx), I_max,  's', 'MarkerSize', 4, 'MarkerFaceColor', 'magenta');



real_data = table();


%Setting up the plot for S(t)
sPlot.LineStyle = "-";
sPlot.LineWidth =2;
SColorCode = [100, 136, 234]./255;
sPlot.Color =SColorCode;

%Setting up the plot for I(t)
iPlot.LineStyle = '-';
iplot.LineWidth =2;
IColorCode = [0.9804, 0.7843, 0.5961];
iPlot.Color=IColorCode;
iPlot.Marker = '*';

%Setting up the plot for R(t)
rPlot.LineStyle = '-';
rplot.LineWidth =2;
RColorCode = [05, 253, 2]./255;
rPlot.Color=RColorCode;
rPlot.Marker = "+";








grid on;


%Variables for legend
leg = {'S(t)', 'I(t)', 'R(t)', 'I$_{max}$'};

    
title_SIR = "SIR model: " +title_postfix;
title(title_SIR, Interpreter='latex');

xlabel('time $t$ (days)', Interpreter='latex');
ylabel('percentage (\%)', Interpreter='latex');
lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');
pos = lgd.Position;
pos(4) = pos(4) *1.2;
lgd.Position = pos;


hold off;

%subplot(2, 2, 2)
hold on;

%Setting up the plot for S'(t)
%sPrimePlot = plot(t(2:end), ds);
%sPrimePlot.LineStyle ="--";
%sPrimePlot.LineWidth =1;
%sPrimeColorCode = [111, 194, 118]./255;
%sPrimePlot.Color = sPrimeColorCode;






%Setting up the plot for I'(t)
%iPrimePlot = plot(t(2:end), dI);
%iPrimePlot.LineStyle = "--";
%iPrimePlot.LineWidth = 1;
%IPrimeColorCode = [217, 107, 107]./255;
%iPrimePlot.Color = IPrimeColorCode;
%leg = {'S\prime(t)', 'I\prime(t)'};
%lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');
%pos = lgd.Position;
%pos(4) = pos(4) *1.2;
%lgd.Position = pos;

hold off;


subplot(2, 1, 2)
grid on;
title_real = "Real data: " + title_postfix;
xlabel('date', Interpreter='latex');
ylabel('percentage (\%)', Interpreter='latex');
title(title_real, Interpreter="latex");
hold on;
if isCovid
 t_real = 1:length(cleaned_dates);

 R_real = ((groupsummary(covid_data, "ObservationDate", "sum", "Recovered").sum_Recovered) + (groupsummary(covid_data, "ObservationDate", "sum", "Deaths").sum_Deaths)) /N;
 I_real = (groupsummary(covid_data, "ObservationDate", "sum", "Confirmed").sum_Confirmed)/N -R_real;
elseif isEbola
     t_real = 1:length(cleaned_dates);
     R_real(1:reverse_gamma, :) = (ebola_data.CumulativeNo_OfConfirmed_ProbableAndSuspectedDeaths(1:reverse_gamma))/N;
     idxs =reverse_gamma+1:length(cleaned_dates);
     R_real(reverse_gamma+1:length(cleaned_dates), :) =(groupsummary(ebola_data, "Date", "sum", "CumulativeNo_OfConfirmed_ProbableAndSuspectedCases").sum_CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(idxs) -groupsummary(ebola_data, "Date", "sum", "CumulativeNo_OfConfirmed_ProbableAndSuspectedCases").sum_CumulativeNo_OfConfirmed_ProbableAndSuspectedCases(idxs-reverse_gamma))/N;

     I_real = (groupsummary(ebola_data, "Date","sum", "CumulativeNo_OfConfirmed_ProbableAndSuspectedCases").sum_CumulativeNo_OfConfirmed_ProbableAndSuspectedCases)/N - R_real;
elseif isSars
     t_real = 1:length(cleaned_dates);
     R_real = (sars_data.NumberOfDeaths + sars_data.NumberRecovered)/N;
     I_real = (sars_data.CumulativeNumberOfCase_s_ /N) - R_real;


end


S_real = 1 - I_real - R_real;

t_real =t_real';
real_data = addvars(real_data, t_real);
real_data = addvars(real_data, S_real);
real_data = addvars(real_data, I_real);
real_data = addvars(real_data, R_real);
observation_dates = cleaned_dates;
real_data = addvars(real_data, observation_dates);
t_real = t_real';

iPlot_real = plot(cleaned_dates, I_real, '*');
rPlot_real = plot(cleaned_dates, R_real, '^');

leg = {'Real I', 'Real R'};

iPlot_real.Color=[240, 128, 128]./255;

rPlot_real.Color=[178, 243, 243]./255;

lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');








hold off;

params_table = table();
params_table = addvars(params_table,I_max);
gamma_div_beta = gamma_used/beta_used;
params_table = addvars(params_table, gamma_div_beta);
S_at_peak = S(max_idx);
params_table = addvars(params_table, S_at_peak);

path = sprintf("results/%s", infection);

write_results(path, results_table, dr_res, real_data, params_table);






%Preparing a grid for the direction field
S_phase = linspace(0, 1, NUMBER_OF_STEPS);
I_phase = linspace(0, 1, NUMBER_OF_STEPS);
[S_grid, I_grid] = meshgrid(S_phase, I_phase);
ds_grid = -beta_used .* S_grid.*I_grid;
dI_grid = (beta_used .* S_grid .* I_grid) - gamma_used .* I_grid;

invalid = (S_grid +I_grid) >1;
ds_grid(invalid) = NaN;
dI_grid(invalid) = NaN;

magnitude = sqrt(ds_grid.^2 + dI_grid.^2);

ds_norm = ds_grid ./magnitude;
dI_norm  = dI_grid ./magnitude;



%Preparing the phase plane for I(S)
phase_space_figure = figure("Name", "Phase potrait");
subplot(2, 1, 1)
xlabel("$S(t)$", Interpreter="latex");
ylabel("$I(S)$", Interpreter="latex");
grid on;
title_phase_str = (sprintf('SIR Phase Plane for S0: %.2f, I0: %.2f', S0, I0));
title(title_phase_str, Interpreter="latex");
hold on;

quiver(S_grid, I_grid, ds_norm, dI_norm, 0.5, 'Color', [0.6 0.6 0.6], 'DisplayName', 'Direction Field');


phasePlot =plot(S, I);
phasePlot.LineWidth =2;
phasePlot.Color = [120, 81, 169]./255;
xlim([0 1]);
ylim([0 1]);
plot(S0, I0, 'go', 'MarkerSize', 8, 'MarkerfaceColor', 'g');
plot(S(end), I(end), 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r');
xline(gamma_used/beta_used, 'm:', 'LineWidth', 2.5, 'DisplayName', 'Epidemic threshold');
leg_phase = { 'Direction field','$I(S)$', '[$S_0$, $I_0$]', '[$S_n$, $I_n$]', 'Epidemic threshold'};
legend(leg_phase, Interpreter='latex', Location='northeast');

subplot(2, 1, 2);
xlabel("$S(t)$", Interpreter="latex");
ylabel("$I(S)$", Interpreter="latex");
hold on;


title(sprintf('SIR Model Phase Plane $\\beta$: %.2f, $\\gamma$: %.2f', beta_used, gamma_used), Interpreter="latex");
for s_0 = PHASE_PORTRAIT_S0:PHASE_PORTRAIT_STEP:1
    for i_0 = PHASE_PORTRAIT_I0
        if s_0 + i_0 <=1
            [~, s_, i_, r_] = solveSIR(beta_used, gamma_used, s_0, i_0, time);
            plot(s_, i_, 'LineWidth', 2);
            plot(s_0, i_0, 'ko', 'MarkerSize', 4, 'MarkerFaceColor', 'k');
        end
    end
end





        








function [isFlat] = eval_height(t)
  isFlat = height(t) >1;
end

function write_results(path, results_table, dr_res, real_data, params_table)
writetable(results_table, path+"/results.json");
writetable(dr_res, path+"/results_derivative.json");
writetable(real_data, path+"/actual_data.json");
writetable(params_table, path+"/params.json")

end

function dAdt = sirOde(~, A, beta, gamma)
dAdt = zeros(2, 1);
dAdt(1) = -beta*A(1)*A(2);
dAdt(2) =  beta*A(1)*A(2) - gamma*A(2);
end
