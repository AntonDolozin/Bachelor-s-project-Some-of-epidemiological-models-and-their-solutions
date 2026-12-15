INFECTIONS = {'covid', 'ebola', 'sars',};

POSTFIX = containers.Map;
POSTFIX("covid") = "Covid-19";
POSTFIX("ebola") = "Ebola";
POSTFIX("sars") = "SARS";


BETA_EBOLA = containers.Map;
BETA_EBOLA('Liberia') = 0.2;
BETA_EBOLA('Guinea') = 0.3;
BETA_EBOLA('Sierra Leone') = 0.325;


GAMMA_EBOLA = containers.Map;
GAMMA_EBOLA('Liberia') =0.13;
GAMMA_EBOLA('Guinea') =0.14;
GAMMA_EBOLA('Sierra Leone') =0.14;



N_EBOLA = containers.Map;
N_EBOLA('Liberia') = 4.52*10^6;
N_EBOLA('Guinea') = 11.47 * 10^6;
N_EBOLA('Sierra Leone') = 7.14 * 10^6;
ACCEPTABLE_COUNTRIES_EBOLA = {'Liberia', 'Guinea', 'Sierra Leone'};


BETA_SARS = 0.25;
GAMMA_SARS = 0.0352;


NUMBER_OF_STEPS =20;
PHASE_PORTRAIT_S0 = 0.15;
PHASE_PORTRAIT_STEP = 0.15;
PHASE_PORTRAIT_I0 = [0.001, 0.05, 0.15, 0.3];



save("consts.mat");