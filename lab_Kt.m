
clc;
close all;

%% 1. Read Data from Simulink

V = squeeze(out.V.Data);
I = squeeze(out.I.Data);

V = V(:);
I = I(:);

%% 2. Calculate Average Current at Each Voltage

V_level = (1:12)';
I_mean = zeros(size(V_level));
I_std = zeros(size(V_level));

for k = 1:length(V_level)

    idx = abs(V - V_level(k)) < 0.01;

    I_mean(k) = mean(I(idx));
    I_std(k) = std(I(idx));

end

%% 3. Input Torque Manually (N.m)

T = [
    0.0000;      % 1 V
    0.0035;      % 2 V
    0.0341;      % 3 V
    0.0459;      % 4 V
    0.0742;      % 5 V
    0.0965;      % 6 V
    0.1154;      % 7 V
    0.1307;      % 8 V
    0.1483;      % 9 V
    0.1601;      % 10 V
    0.1730;      % 11 V
    0.1860       % 12 V
    ];

%% 4. Figure 1: Voltage vs Current

figure('Color','w');

errorbar(V_level,I_mean,I_std,...
    'b-o','LineWidth',1.5,...
    'MarkerFaceColor','b');

xlabel('Voltage (V)');
ylabel('Current (A)');
title('Voltage vs Current');

xticks(1:12);
grid on;

exportgraphics(gcf,'Voltage_vs_Current_3.png',...
    'Resolution',300);

%% 5. Figure 2: Voltage vs Torque

figure('Color','w');

plot(V_level,T,'b-o',...
    'LineWidth',1.5,...
    'MarkerFaceColor','b');

xlabel('Voltage (V)');
ylabel('Torque (N.m)');
title('Voltage vs Torque');

xticks(1:12);
grid on;

exportgraphics(gcf,'Voltage_vs_Torque_3.png',...
    'Resolution',300);

%% 6. Display Results

Results = table(V_level,I_mean,I_std,T,...
    'VariableNames',{'Voltage_V',...
    'Current_A','Current_SD_A','Torque_Nm'});

disp(Results);

%% 7. Save Data

save('DC_Motor_V_I_T.mat',...
    'V','I','V_level','I_mean','I_std','T');
