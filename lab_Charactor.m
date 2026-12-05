clc;
clear;
close all;

%% ===================== SETTINGS =====================

folder = 'Experiment_2_Motor_Characteristics';

if ~exist(folder,'dir')
    mkdir(folder);
end

%% ===================== EXPERIMENT DATA =====================

V = (1:12)';

% Current (A) - Round 1
I1 = [
    7.00
    7.28
    7.62
    8.09
    8.55
    9.21
    9.63
    9.96
    10.28
    10.58
    10.88
    11.11
];

% Current (A) - Round 2
I2 = [
    7.00
    7.25
    7.73
    8.09
    8.89
    9.31
    9.69
    9.99
    10.29
    10.58
    10.85
    11.12
];

% Current (A) - Round 3
I3 = [
    7.00
    7.37
    7.89
    8.17
    8.74
    9.24
    9.60
    9.93
    10.24
    10.54
    10.76
    11.05
];

% Torque (N.m) - Round 1
T1 = [
    0.002
    0.006
    0.018
    0.037
    0.047
    0.074
    0.092
    0.112
    0.140
    0.153
    0.162
    0.184
];

% Torque (N.m) - Round 2
T2 = [
    0.001
    0.003
    0.012
    0.022
    0.056
    0.075
    0.094
    0.111
    0.125
    0.138
    0.151
    0.164
];

% Torque (N.m) - Round 3
T3 = [
    0.000
    0.004
    0.034
    0.046
    0.074
    0.096
    0.115
    0.131
    0.148
    0.160
    0.173
    0.186
];

%% ===================== AVERAGE DATA =====================

I_mean = mean([I1 I2 I3],2);
T_mean = mean([T1 T2 T3],2);

I_std = std([I1 I2 I3],0,2);
T_std = std([T1 T2 T3],0,2);

Experiment_Data = table( ...
    V,I_mean,T_mean,I_std,T_std, ...
    'VariableNames', ...
    {'Voltage_V','Current_A','Torque_Nm', ...
     'Current_SD','Torque_SD'});

disp(Experiment_Data);

writetable(Experiment_Data, ...
    fullfile(folder,'Experiment_Data.csv'));

%% ===================== MOTOR CONSTANTS =====================

% Armature Resistance
% V = Ra*I + b

p_R = polyfit(I_mean,V,1);

Ra = p_R(1);

% Torque Constant
% T = Kt*I + b

p_T = polyfit(I_mean,T_mean,1);

Kt = p_T(1);

% Back EMF Constant
Ke = Kt;

fprintf('\n========== MOTOR CONSTANTS ==========\n');

fprintf('Ra = %.6f Ohm\n',Ra);
fprintf('Kt = %.6f N.m/A\n',Kt);
fprintf('Ke = %.6f V.s/rad\n',Ke);

%% ===================== MOTOR CHARACTERISTICS =====================

Voltage_levels = [3 6 9 12];

num_points = 200;

colors = lines(length(Voltage_levels));

% Prepare result arrays

Torque = zeros(num_points,length(Voltage_levels));
Current = zeros(num_points,length(Voltage_levels));
Omega = zeros(num_points,length(Voltage_levels));
Speed = zeros(num_points,length(Voltage_levels));

P_in = zeros(num_points,length(Voltage_levels));
P_out = zeros(num_points,length(Voltage_levels));

Efficiency = NaN(num_points,length(Voltage_levels));

%% ===================== CALCULATION =====================

for k = 1:length(Voltage_levels)

    Vs = Voltage_levels(k);

    % Stall Current
    I_stall = Vs/Ra;

    % Stall Torque
    T_stall = Kt*I_stall;

    % Torque Range
    Torque(:,k) = linspace(0,T_stall,num_points)';

    % Motor Current
    Current(:,k) = Torque(:,k)/Kt;

    % Angular Velocity
    Omega(:,k) = ...
        (Vs-Ra*Current(:,k))/Ke;

    Omega(:,k) = max(Omega(:,k),0);

    % Convert rad/s to rpm
    Speed(:,k) = Omega(:,k)*60/(2*pi);

    % Input Power
    P_in(:,k) = Vs*Current(:,k);

    % Output Power
    P_out(:,k) = Torque(:,k).*Omega(:,k);

    % Efficiency
    idx = P_in(:,k)>0;

    Efficiency(idx,k) = ...
        P_out(idx,k)./P_in(idx,k)*100;

end

%% ===================== FIGURE 7 =====================
% Speed vs Torque

fig7 = figure('Color','w', ...
    'Position',[100 100 850 450]);

hold on;

for k = 1:length(Voltage_levels)

    plot(Torque(:,k),Speed(:,k), ...
        'Color',colors(k,:), ...
        'LineWidth',1.8, ...
        'DisplayName', ...
        sprintf('%d V',Voltage_levels(k)));

end

xlabel('Torque (N.m)');
ylabel('Motor Speed (rpm)');
title('Motor Speed vs Torque');

legend('Location','best');
grid on;

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig7,fullfile(folder, ...
    'Fig7_Speed_vs_Torque.fig'));

exportgraphics(fig7,fullfile(folder, ...
    'Fig7_Speed_vs_Torque.png'), ...
    'Resolution',300);

%% ===================== FIGURE 8 =====================
% Current vs Torque

fig8 = figure('Color','w', ...
    'Position',[100 100 850 450]);

hold on;

for k = 1:length(Voltage_levels)

    plot(Torque(:,k),Current(:,k), ...
        'Color',colors(k,:), ...
        'LineWidth',1.8, ...
        'DisplayName', ...
        sprintf('%d V',Voltage_levels(k)));

end

xlabel('Torque (N.m)');
ylabel('Motor Current (A)');
title('Motor Current vs Torque');

legend('Location','best');
grid on;

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig8,fullfile(folder, ...
    'Fig8_Current_vs_Torque.fig'));

exportgraphics(fig8,fullfile(folder, ...
    'Fig8_Current_vs_Torque.png'), ...
    'Resolution',300);

%% ===================== FIGURE 9 =====================
% Output Power vs Torque

fig9 = figure('Color','w', ...
    'Position',[100 100 850 450]);

hold on;

for k = 1:length(Voltage_levels)

    plot(Torque(:,k),P_out(:,k), ...
        'Color',colors(k,:), ...
        'LineWidth',1.8, ...
        'DisplayName', ...
        sprintf('%d V',Voltage_levels(k)));

end

xlabel('Torque (N.m)');
ylabel('Output Power (W)');
title('Motor Output Power vs Torque');

legend('Location','best');
grid on;

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig9,fullfile(folder, ...
    'Fig9_Output_Power_vs_Torque.fig'));

exportgraphics(fig9,fullfile(folder, ...
    'Fig9_Output_Power_vs_Torque.png'), ...
    'Resolution',300);

%% ===================== FIGURE 10 =====================
% Efficiency vs Torque

fig10 = figure('Color','w', ...
    'Position',[100 100 850 450]);

hold on;

for k = 1:length(Voltage_levels)

    plot(Torque(:,k),Efficiency(:,k), ...
        'Color',colors(k,:), ...
        'LineWidth',1.8, ...
        'DisplayName', ...
        sprintf('%d V',Voltage_levels(k)));

end

xlabel('Torque (N.m)');
ylabel('Efficiency (%)');
title('Motor Efficiency vs Torque');

legend('Location','best');
grid on;
ylim([0 105]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig10,fullfile(folder, ...
    'Fig10_Efficiency_vs_Torque.fig'));

exportgraphics(fig10,fullfile(folder, ...
    'Fig10_Efficiency_vs_Torque.png'), ...
    'Resolution',300);

%% ===================== FIGURE 11 =====================
% Input Power vs Torque

fig11 = figure('Color','w', ...
    'Position',[100 100 850 450]);

hold on;

for k = 1:length(Voltage_levels)

    plot(Torque(:,k),P_in(:,k), ...
        'Color',colors(k,:), ...
        'LineWidth',1.8, ...
        'DisplayName', ...
        sprintf('%d V',Voltage_levels(k)));

end

xlabel('Torque (N.m)');
ylabel('Input Power (W)');
title('Motor Input Power vs Torque');

legend('Location','best');
grid on;

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig11,fullfile(folder, ...
    'Fig11_Input_Power_vs_Torque.fig'));

exportgraphics(fig11,fullfile(folder, ...
    'Fig11_Input_Power_vs_Torque.png'), ...
    'Resolution',300);

%% ===================== SUMMARY TABLE =====================

n = length(Voltage_levels);

Stall_Torque = zeros(n,1);
Stall_Current = zeros(n,1);
No_Load_Speed = zeros(n,1);
Max_Power = zeros(n,1);
Torque_at_Max_Power = zeros(n,1);
Efficiency_at_Max_Power = zeros(n,1);

for k = 1:n

    Stall_Torque(k) = max(Torque(:,k));
    Stall_Current(k) = max(Current(:,k));
    No_Load_Speed(k) = max(Speed(:,k));

    [Max_Power(k),idx] = max(P_out(:,k));

    Torque_at_Max_Power(k) = Torque(idx,k);

    Efficiency_at_Max_Power(k) = ...
        Efficiency(idx,k);

end

Result = table( ...
    Voltage_levels', ...
    No_Load_Speed, ...
    Stall_Current, ...
    Stall_Torque, ...
    Max_Power, ...
    Torque_at_Max_Power, ...
    Efficiency_at_Max_Power, ...
    'VariableNames', ...
    {'Voltage_V', ...
     'No_Load_Speed_rpm', ...
     'Stall_Current_A', ...
     'Stall_Torque_Nm', ...
     'Max_Output_Power_W', ...
     'Torque_at_Max_Power_Nm', ...
     'Efficiency_at_Max_Power_percent'});

disp(' ');
disp('========== MOTOR CHARACTERISTICS ==========');
disp(Result);

writetable(Result, ...
    fullfile(folder,'Motor_Characteristics.csv'));

%% ===================== SAVE DATA =====================

save(fullfile(folder,'Motor_Characteristics.mat'), ...
    'Ra','Kt','Ke', ...
    'Voltage_levels', ...
    'Torque','Current','Omega','Speed', ...
    'P_in','P_out','Efficiency', ...
    'Experiment_Data','Result');

%% ===================== FINISH =====================

fprintf('\n===================================\n');
fprintf('EXPERIMENT 2 COMPLETED\n');
fprintf('All data and figures saved.\n');
fprintf('Folder: %s\n',fullfile(pwd,folder));
fprintf('===================================\n');