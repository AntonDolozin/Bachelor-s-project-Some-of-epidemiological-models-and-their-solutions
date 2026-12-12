

%Demo for academic advisor;
%The defined structure will be used later in parser file (if possible)

clc; 
clear;
close all;


load("consts.mat", "INFECTIONS")

%Request the setting as a parameter

%msgbox("Available datase")


isCovid = false;
isEbola = false;
isInfluenza = false;

infection = input("Enter an infection for SIR model :\n", "s");
infection = lower(infection);
assert(ismember(infection, INFECTIONS))





%Read the datasets
if strcmp(infection, 'ebola')
    isEbola = true;
elseif strcmp(infection, 'covid')
    isCovid = true;
elseif strcmp(infection, 'influenza')
    isInfluenza =true;
end

if isEbola
    acceptable_countires = {'Liberia', 'Guinea', 'Sierra Leone'}
   % ebola_data = readtable("data/ebola/ebola-sierra-leone-inf.csv");
   ebola_data = readtable("data/ebola/ebola_2014_2016_clean.csv");
  

elseif isCovid
    covid_data_weekly = readtable("data/covid/paramsWeekly.csv");
    covid_data_gamma = readtable("data/covid/params.csv");
    covid_data = readtable("data/covid/covid_19_data.csv");
end





%Find the available countries
if isCovid
 countries = unique(covid_data_weekly.Country);


%Getting the country from the user. For covid dataset specifically:
 country = input("Enter the country for modelling: \n", "s");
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



 gamma_used = covid_data_gamma.Gamma;
 beta_used = covid_data_gamma.RecentBeta;
 %beta_used = 0.0017
 N = covid_data_gamma.TotalPopulation;
elseif isEbola


    countries = unique(ebola_data.Country);
    country = input("Enter the country for modelling: \n", "s");
    assert(ismember({country}, countries), "Enter a valid country.");
    mask= strcmp(ebola_data.Country, country);
    ebola_data=ebola_data(mask, :)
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

%b = input('Enter beta parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
%g = input('Enter gamma parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
%I0 = input('Enter initial condition for function of infected I(t) (between 0 and 1): \n', 's');
time = zeros(2, 1);
tmp = sscanf(time_span, '%f,%f');

time(1) = tmp(1);
time(2) = tmp(2);
if isCovid
 cleaned_dates = unique(covid_data.ObservationDate);
 starting_date = cleaned_dates(time(1));

 R0 = ((sum(covid_data.Deaths(covid_data.ObservationDate ==starting_date))) + sum(covid_data.Recovered(covid_data.ObservationDate==starting_date)))/N;
 I0 = sum(covid_data.Confirmed(covid_data.ObservationDate==starting_date))/N;
elseif isEbola
    cleaned_dates = unique(ebola_data.Date);

end

S0 = 1- I0 - R0;
y0= zeros(2, 1);
y0(1) = S0;
y0(2) = I0;

%b_converted = sscanf(b, '%f');
%g_converted = sscanf(g, '%f');

%Validating values from user
%assert((0<b_converted)&&(b_converted<1), 'Beta must be between 0 and 1.');
%assert((0<g_converted) &&(g_converted)<1, 'Gamma must be between 0 and 1.');
%assert((0<y0(1)) &&(y0(1)<1), 'Initial condition must be between 0 and 1.');
assert(time(1)<time(2), 'Lower boundary of time span should be lesser than upper boundary.')

%Usually, ode45 is using for solving the systems of differential equations
[t, y] = ode45(@(t, A, beta, gamma)odefun(t, A, beta_used, gamma_used), time, y0);



%Extracting the values of each function
S = y(:, 1);
I = y(:, 2);
%Function for recovered or dead R(t) can be calculated much more simply:
%R(t) = 1 - S(t) - I(t);
%For illustrative purposes, R(t) is calculated numerically
R = 1- S - I;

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
if isCovid
 step = (time(2)-time(1))/length(t);
 forecast_date = starting_date + days(1:step:(time(2)-time(1)));
 forecast_date = forecast_date';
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



%Opening figure for plots 
main_figure =figure;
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
%xlim([time(1), time(2)]);
%xticks([time(1)+3, time(2)-1]);

%xticklabels({string(forecast_date(1)), string(forecast_date(end))});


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

%Setting up the plot for R(t)
rPlot.LineStyle = '-';
rplot.LineWidth =2;
RColorCode = [05, 253, 2]./255;
rPlot.Color=RColorCode;








grid on;


%Variables for legend
leg = {'S(t)', 'I(t)', 'R(t)'};

    
   



title("SIR model", Interpreter='latex');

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
sPrimePlot = plot(t(2:end), ds);
sPrimePlot.LineStyle ="--";
sPrimePlot.LineWidth =1;
sPrimeColorCode = [111, 194, 118]./255;
sPrimePlot.Color = sPrimeColorCode;




%Setting up the plot for I'(t)
iPrimePlot = plot(t(2:end), dI);
iPrimePlot.LineStyle = "--";
iPrimePlot.LineWidth = 1;
IPrimeColorCode = [217, 107, 107]./255;
iPrimePlot.Color = IPrimeColorCode;
%leg = {'S\prime(t)', 'I\prime(t)'};
%lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');
%pos = lgd.Position;
%pos(4) = pos(4) *1.2;
%lgd.Position = pos;

hold off;


subplot(2, 1, 2)
hold on;
if isCovid
 t_real = 1:length(cleaned_dates);

 R_real = ((groupsummary(covid_data, "ObservationDate", "sum", "Recovered").sum_Recovered) + (groupsummary(covid_data, "ObservationDate", "sum", "Deaths").sum_Deaths)) /N;
 I_real = (groupsummary(covid_data, "ObservationDate", "sum", "Confirmed").sum_Confirmed)/N;
end
S_real = 1 - I_real - R_real;

t_real =t_real';
real_data = addvars(real_data, t_real);
real_data = addvars(real_data, S_real);
real_data = addvars(real_data, I_real);
real_data = addvars(real_data, R_real);
if isCovid
 observation_dates = cleaned_dates;
end
real_data = addvars(real_data, observation_dates);
t_real = t_real';

sPlot_real = plot(t_real, S_real);
iPlot_real = plot(t_real, I_real);
rPlot_real = plot(t_real, R_real);

leg = {'Real S(t)', 'Real I(t)', 'Real R(t)'};

%Setting a plot for real data of susceptible persons

sPlot_real.LineStyle = "-";
sPlot_real.LineWidth =2;
sPlot_real.Color =SColorCode;

iPlot_real.LineStyle = '-';
iplot_real.LineWidth =2;
iPlot_real.Color=IColorCode;

rPlot_real.LineStyle = '-';
rplot_real.LineWidth =2;
rPlot_real.Color=RColorCode;
lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');









hold off;

%results_json=jsonencode(results_table);
if isCovid
 writetable(results_table, "results/covid/results.json", "WriteMode","overwrite");
 writetable(dr_res, "results/covid/results_derivative.json", "WriteMode","overwrite");
 writetable(real_data, "results/covid/actual_data.json", "WriteMode","overwrite");

end


%Defining a system of DEs
function dSdt = odefun(t, A, beta, gamma)
 dSdt = zeros(2, 1);
 dSdt(1) = (-beta*A(1)*A(2));
 dSdt(2) = (beta*A(1)*A(2)) - gamma*A(2);

end
