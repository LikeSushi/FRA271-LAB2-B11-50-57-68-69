
clc;
close all;

%% ===================== SETTINGS =====================

round_num = 3;

main_folder = 'LogAnti_Experiment_3';

folder = fullfile(main_folder, ...
    sprintf('LogAnti_Round_%d',round_num));

% Supply Voltage
Vs = 12;

% PWM Maximum
PWM_max = 65535;

% Experiment Time
T_total = 150;

% Voltage command sequence
V_sequence = [0 1 2 3 4 5 6 7 8 9 10 11 12]';

% Time per voltage level
T_step = 10;

% Averaging time
T_avg = 5;

% Prevent overwriting
if exist(folder,'dir')
    error('Folder already exists: %s',folder);
end

if ~exist('out','var')
    error('No Simulink data found. Run Simulink first.');
end

%% ===================== GET DATA =====================

% Motor Speed
time = double(out.w.Time(:));
w = double(out.w.Data(:));

% Keep positive and negative direction
speed = w * 60/(2*pi);

% Motor Current
time_I = double(out.I.Time(:));
current = double(out.I.Data(:));

% PWM
time_pwm = double(out.pwm.Time(:));
pwm_raw = double(out.pwm.Data(:));

% Voltage Command
time_V = double(out.V.Time(:));
V = double(out.V.Data(:));

% Convert PWM to Percentage
PWM = pwm_raw / PWM_max * 100;

% Duty Cycle (0-1)
D = pwm_raw / PWM_max;

% Locked Anti-Phase Average Motor Voltage
V_motor = (2*D - 1)*Vs;

%% ===================== CHECK DATA =====================

fprintf('\n========== ROUND %d ==========\n',round_num);

fprintf('Speed data   : %.2f s\n',max(time));
fprintf('Current data : %.2f s\n',max(time_I));
fprintf('PWM data     : %.2f s\n',max(time_pwm));
fprintf('Voltage data : %.2f s\n',max(time_V));

assert(numel(time)==numel(speed), ...
    'Speed data size mismatch');

assert(numel(time_I)==numel(current), ...
    'Current data size mismatch');

assert(numel(time_pwm)==numel(PWM), ...
    'PWM data size mismatch');

assert(numel(time_V)==numel(V), ...
    'Voltage data size mismatch');

if any(PWM < -0.1 | PWM > 100.1)
    warning('PWM data is outside the expected range.');
end

%% ===================== CREATE FOLDER =====================

mkdir(folder);

save(fullfile(folder,'Raw_Data.mat'),'out');

%% ===================== RAW DATA TABLE =====================

% Use speed time as reference

[tI_unique,idxI] = unique(time_I);
[tP_unique,idxP] = unique(time_pwm);
[tV_unique,idxV] = unique(time_V);

current_sync = interp1( ...
    tI_unique,current(idxI),time, ...
    'linear',NaN);

PWM_sync = interp1( ...
    tP_unique,PWM(idxP),time, ...
    'previous',NaN);

V_sync = interp1( ...
    tV_unique,V(idxV),time, ...
    'previous',NaN);

% Average motor voltage from PWM
V_motor_sync = (2*PWM_sync/100 - 1)*Vs;

Raw_Table = table( ...
    time,V_sync,V_motor_sync, ...
    speed,current_sync,PWM_sync, ...
    'VariableNames', ...
    {'Time_s','Voltage_Command_V', ...
     'Motor_Voltage_Est_V','Speed_rpm', ...
     'Current_A','PWM_percent'});

writetable(Raw_Table, ...
    fullfile(folder,'LAP_Raw_Table.csv'));

%% ===================== AVERAGE DATA =====================

% 13 voltage levels from 0 to 12 V
V_levels = (0:12)';

n = length(V_levels);

avg_V = nan(n,1);
avg_PWM = nan(n,1);
avg_Vmotor = nan(n,1);

avg_speed = nan(n,1);
avg_current = nan(n,1);

std_speed = nan(n,1);
std_current = nan(n,1);

for k = 1:n

    % Find first interval of each voltage command
    step_index = find( ...
        V_sequence == V_levels(k),1,'first');

    % Last 5 seconds of each interval
    t1 = step_index*T_step - T_avg;
    t2 = step_index*T_step;

    idx_w = time >= t1 & time < t2;

    idx_I = time_I >= t1 & time_I < t2;

    idx_pwm = time_pwm >= t1 & time_pwm < t2;

    idx_V = time_V >= t1 & time_V < t2;

    % Check data
    if ~any(idx_w) || ~any(idx_I) || ...
       ~any(idx_pwm) || ~any(idx_V)

        error('Missing data at Voltage Command %.1f V', ...
            V_levels(k));
    end

    % Average voltage command
    avg_V(k) = mean(V(idx_V),'omitnan');

    % Average PWM
    avg_PWM(k) = mean(PWM(idx_pwm),'omitnan');

    % Estimated average motor voltage
    avg_Vmotor(k) = mean(V_motor(idx_pwm),'omitnan');

    % Average speed and current
    avg_speed(k) = mean(speed(idx_w),'omitnan');

    avg_current(k) = mean(current(idx_I),'omitnan');

    % Standard deviation
    std_speed(k) = std(speed(idx_w),'omitnan');

    std_current(k) = std(current(idx_I),'omitnan');

end

%% ===================== RESULT TABLE =====================

Result = table( ...
    V_levels,avg_V,avg_PWM,avg_Vmotor, ...
    avg_speed,avg_current, ...
    std_speed,std_current, ...
    'VariableNames', ...
    {'Voltage_Level_V', ...
     'Voltage_Command_V', ...
     'PWM_percent', ...
     'Motor_Voltage_Est_V', ...
     'Speed_rpm', ...
     'Current_A', ...
     'Speed_SD', ...
     'Current_SD'});

disp(' ');
disp('========== EXPERIMENT RESULTS ==========');
disp(Result);

writetable(Result, ...
    fullfile(folder,'LAP_Results.csv'));

save(fullfile(folder,'Summary_Data.mat'), ...
    'Result','Raw_Table','Vs','V_sequence');

%% ===================== FIGURE 1 =====================
% Voltage Command vs Time

fig1 = figure('Name','Voltage Command vs Time', ...
    'Color','w','Position',[100 100 850 450]);

stairs(time_V,V,'k','LineWidth',1.5);

xlabel('Time (s)');
ylabel('Voltage Command (V)');
title('Voltage Command vs Time');

grid on;
xlim([0 T_total]);
ylim([-0.5 12.5]);

save_plot(fig1,folder,'Fig1_Voltage_Command_vs_Time');

%% ===================== FIGURE 2 =====================
% Average Motor Voltage vs Time

fig2 = figure('Name','Motor Voltage vs Time', ...
    'Color','w','Position',[100 100 850 450]);

stairs(time_pwm,V_motor,'m','LineWidth',1.5);

yline(0,'--k');

xlabel('Time (s)');
ylabel('Estimated Motor Voltage (V)');
title('Average Motor Voltage vs Time');

grid on;
xlim([0 T_total]);
ylim([-Vs-1 Vs+1]);

save_plot(fig2,folder,'Fig2_Motor_Voltage_vs_Time');

%% ===================== FIGURE 3 =====================
% Motor Speed vs Time

fig3 = figure('Name','Motor Speed vs Time', ...
    'Color','w','Position',[100 100 850 450]);

plot(time,speed,'b','LineWidth',1.5);

yline(0,'--k');

xlabel('Time (s)');
ylabel('Motor Speed (rpm)');
title('Motor Speed vs Time');

grid on;
xlim([0 T_total]);

save_plot(fig3,folder,'Fig3_Speed_vs_Time');

%% ===================== FIGURE 4 =====================
% Motor Current vs Time

fig4 = figure('Name','Motor Current vs Time', ...
    'Color','w','Position',[100 100 850 450]);

plot(time_I,current,'r','LineWidth',1.5);

xlabel('Time (s)');
ylabel('Motor Current (A)');
title('Motor Current vs Time');

grid on;
xlim([0 T_total]);

save_plot(fig4,folder,'Fig4_Current_vs_Time');

%% ===================== FIGURE 5 =====================
% PWM Duty Cycle vs Time

fig5 = figure('Name','PWM Duty Cycle vs Time', ...
    'Color','w','Position',[100 100 850 450]);

stairs(time_pwm,PWM,'k','LineWidth',1.5);

yline(50,'--r','50% Duty Cycle');

xlabel('Time (s)');
ylabel('PWM Duty Cycle (%)');
title('PWM Duty Cycle vs Time');

grid on;
xlim([0 T_total]);
ylim([-5 105]);

save_plot(fig5,folder,'Fig5_PWM_vs_Time');

%% ===================== FIGURE 6 =====================
% PWM vs Average Speed

fig6 = figure('Name','PWM vs Average Speed', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(avg_PWM,avg_speed,std_speed, ...
    '-ob','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','b');

xline(50,'--k');
yline(0,'--k');

xlabel('PWM Duty Cycle (%)');
ylabel('Average Motor Speed (rpm)');
title('PWM Duty Cycle vs Average Motor Speed');

grid on;
xlim([0 100]);

save_plot(fig6,folder,'Fig6_PWM_vs_Speed');

%% ===================== FIGURE 7 =====================
% PWM vs Average Current

fig7 = figure('Name','PWM vs Average Current', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(avg_PWM,avg_current,std_current, ...
    '-or','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','r');

xline(50,'--k');

xlabel('PWM Duty Cycle (%)');
ylabel('Average Motor Current (A)');
title('PWM Duty Cycle vs Average Motor Current');

grid on;
xlim([0 100]);

save_plot(fig7,folder,'Fig7_PWM_vs_Current');

%% ===================== FIGURE 8 =====================
% Average Motor Voltage vs Speed

fig8 = figure('Name','Voltage vs Speed', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(avg_Vmotor,avg_speed,std_speed, ...
    '-ob','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','b');

xline(0,'--k');
yline(0,'--k');

xlabel('Estimated Motor Voltage (V)');
ylabel('Average Motor Speed (rpm)');
title('Motor Voltage vs Average Motor Speed');

grid on;
xlim([-Vs Vs]);

save_plot(fig8,folder,'Fig8_Voltage_vs_Speed');

%% ===================== FIGURE 9 =====================
% Average Motor Voltage vs Current

fig9 = figure('Name','Voltage vs Current', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(avg_Vmotor,avg_current,std_current, ...
    '-or','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','r');

xline(0,'--k');

xlabel('Estimated Motor Voltage (V)');
ylabel('Average Motor Current (A)');
title('Motor Voltage vs Average Motor Current');

grid on;
xlim([-Vs Vs]);

save_plot(fig9,folder,'Fig9_Voltage_vs_Current');

%% ===================== FINISH =====================

fprintf('\n===================================\n');
fprintf('LOCKED ANTI-PHASE EXPERIMENT\n');
fprintf('ROUND %d COMPLETED\n',round_num);
fprintf('All data and figures saved.\n');
fprintf('Folder: %s\n',fullfile(pwd,folder));
fprintf('===================================\n');

%% ===================== LOCAL FUNCTION =====================

function save_plot(fig,folder,filename)

    set(gca,'FontName','Times New Roman', ...
        'FontSize',12,'LineWidth',1);

    savefig(fig,fullfile(folder, ...
        [filename '.fig']));

    exportgraphics(fig,fullfile(folder, ...
        [filename '.png']), ...
        'Resolution',300);

end
