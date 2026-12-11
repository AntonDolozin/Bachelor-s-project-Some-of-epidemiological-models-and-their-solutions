

%Demo for academic advisor;
%The defined structure will be used later in parser file (if possible)

clc; 
clear;
close all;

%Request the setting as a parameter

%infections = {'ebola', 'covid', 'influenza'};

%infection = input()




%Read the datasets
ebola_data = readtable("sir/data/covid/ebola-sierra-leone-inf.csv");

covid_data_weekly = readtable("data/covid/paramsWeekly.csv");
covid_data_gamma = readtable("data/covid/params.csv");
covid_data = readtable("sir/data/covid/covid_19_data.csv");





%Find the available countries
countries = unique(covid_data_weekly.Country);


%Getting the country from the user. For covid dataset specifically:
country = input("Enter the country for modelling: \n", "s");
assert(ismember({country}, countries), "Enter a valid country.");

%Removing all of the rows from dataset that do not belong to a given
%country.
mask = strcmp(covid_data_weekly.Country, country);
covid_data_weekly =covid_data_weekly(mask, :)

%Getting gamma for dataset.
mask = strcmp(covid_data_gamma.Country, country);
covid_data_gamma = covid_data_gamma(mask, :);

mask= strcmp(covid_data.Country_Region, country);
covid_data=covid_data(mask, :);

gamma_covid = covid_data_gamma.Gamma;
beta_covid = covid_data_gamma.RecentBeta;
N = covid_data_gamma.TotalPopulation

t_interval = [0, length(covid_data_weekly.Country)-1];











%Functions for infected persons I(t), recovered persons R(t) and susceptible ones S(t) are combined
%in one vector A.
% A(1) is S(t) while A(2) is I(t), A(3) is R(T)
%b is beta, gamma is gamma.
  


%initial conditions 
results_table = table();
time_span = input('Enter a timespan (two values): \n', 's');

%Functionality from the SIS model. This demo uses real data for gamma, beta
%and initial conditions.

%b = input('Enter beta parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
%g = input('Enter gamma parameter for system of differential equations: (Nonzero, within [0,1] interval) \n', 's');
%I0 = input('Enter initial condition for function of infected I(t) (between 0 and 1): \n', 's');
R0 = 0;

time = zeros(2, 1);
tmp = sscanf(time_span, '%f,%f');

time(1) = tmp(1);
time(2) = tmp(2);
tmp_I0  = sscanf(I0, '%f');
S0 = 1- tmp_I0;
y0= zeros(3, 1);
y0(1) = S0;
y0(2) = tmp_I0;
y0(3) = R0;

%b_converted = sscanf(b, '%f');
%g_converted = sscanf(g, '%f');

%Validating values from user
%assert((0<b_converted)&&(b_converted<1), 'Beta must be between 0 and 1.');
%assert((0<g_converted) &&(g_converted)<1, 'Gamma must be between 0 and 1.');
assert((0<y0(1)) &&(y0(1)<1), 'Initial condition must be between 0 and 1.');
assert(time(1)<time(2), 'Lower boundary of time span should be lesser than upper boundary.')
assert((t_interval(1)<=time(1)) &&(time(1)<t_interval(2)), 'Lower boundary of time span should fit into a time interval.');
assert((t_interval(1)<=time(2)) &&(time(2)<=t_interval(2)), 'Upper boundary of time span should fit into a time interval.');



%Usually, ode45 is using for solving the systems of differential equations
[t, y] = ode45(@(t, A, beta, gamma)odefun(t, A, beta_covid, gamma_covid), time, y0);



%Extracting the values of each function
S = y(:, 1);
I = y(:, 2);
%Function for recovered or dead R(t) can be calculated much more simply:
%R(t) = 1 - S(t) - I(t);
%For illustrative purposes, R(t) is calculated numerically
R = y(:, 3);

ds = diff(S)./diff(t);
dI = diff(I)./diff(t);
dR = diff(R)./diff(t);






%Adding respective columns with results to table
results_table= addvars(results_table, t);
results_table= addvars(results_table, S);
results_table = addvars(results_table, I);



%Opening figure for plots 
main_figure =figure;
picture_width = 20;
height_ratio =0.65;

set(main_figure,'Units','centimeters','Position',[3 3 picture_width height_ratio*picture_width]);
pos = get(main_figure,'Position');
set(findall(main_figure, '-property', 'Interpreter'), 'Interpreter', 'latex');
set(findall(main_figure, '-property', 'TickLabelInterpreter'), 'TickLabelInterpreter', 'latex');
set(findall(main_figure, '-property', 'Box'), 'Box', 'off');
set(main_figure,'PaperPositionMode','Auto','PaperUnits','centimeters','PaperSize',[pos(3), pos(4)]);
hold on;
sPlot =plot(t, S);
iPlot = plot(t, I);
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


if endemic_ratio <1
    endemic_I =I(end);
    endemic_t = t(end);
    endemicEqPlot = plot(endemic_t, endemic_I);
    set(endemicEqPlot, 'Marker', 'o');
    endemicEqPlot.MarkerEdgeColor = [0.85 0.47 0.32];

end




grid on;


if endemic_ratio <1
    endemic_I =I(end);
    endemic_t = t(end);
    endemicEqPlot = plot(endemic_t, endemic_I);
    set(endemicEqPlot, 'Marker', 'o');
    endemicEqPlot.MarkerEdgeColor = [0.85 0.47 0.32];
    endemicEqPlot.MarkerFaceColor = [0.1 0.25 0.89];

end

%Variables for legend
if endemic_ratio <1
    %Variables for legend
    leg = {'S(t)', 'I(t)', 'S\prime(t)', 'I\prime(t)', 'I(t)\approx1-\frac{\gamma}{\beta}'};
else
 leg = {'S(t)', 'I(t)', 'S\prime(t)', 'I\prime(t)'};
end

    
   



title("SIS model", Interpreter='latex');

xlabel('time $t$ (months)', Interpreter='latex');
ylabel('percentage (\%)', Interpreter='latex');
lgd =legend(leg, 'Orientation','horizontal', 'Location', 'southeast', Interpreter='latex');
pos = lgd.Position;
%pos(3) = pos(3) *1.2;
pos(4) = pos(4) *1.2;
lgd.Position = pos;



hold off;

%Defining a system of DEs
function dSdt = odefun(t, A, beta, gamma)
 dSdt = zeros(3, 1);
 dSdt(1) = (-beta*A(1)*A(2));
 dSdt(2) = (beta*A(1)*A(2)) - gamma*A(2);
 dSdt(3) = gamma * A(3)

end
