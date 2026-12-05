
clc;

%% ===================== SETTINGS =====================

% เปลี่ยนเป็น 1, 2, 3 ตามรอบการทดลอง
round_num = 1;

% โฟลเดอร์หลักสำหรับเริ่มทดลองชุดใหม่
main_folder = 'LogAnti_Experiment_3';

folder = fullfile(main_folder, ...
    sprintf('LogAnti_Round_%d', round_num));

% ป้องกันข้อมูลเดิมถูกเขียนทับ
if exist(folder, 'dir')
    error('Folder already exists: %s', folder);
end

% ตรวจสอบข้อมูล Simulink
if ~exist('out', 'var')
    error('No Simulink data found. Run Simulink first.');
end

%% ===================== GET DATA =====================

time = double(out.w.Time(:));
speed = abs(double(out.w.Data(:))) * 60/(2*pi);

time_I = double(out.I.Time(:));
current = double(out.I.Data(:));

time_pwm = double(out.pwm.Time(:));
pwm_raw = double(out.pwm.Data(:));

% Convert PWM Raw to Percentage
PWM = pwm_raw / 65535 * 100;

%% ===================== CHECK DATA =====================

fprintf('\n========== ROUND %d ==========\n', round_num);

fprintf('Speed data: %.2f s\n', max(time));
fprintf('Current data: %.2f s\n', max(time_I));
fprintf('PWM data: %.2f s\n', max(time_pwm));

% ตรวจสอบว่าข้อมูลมีจำนวนตรงกัน
assert(numel(time)==numel(speed), ...
    'Speed data size mismatch');

assert(numel(time_I)==numel(current), ...
    'Current data size mismatch');

assert(numel(time_pwm)==numel(PWM), ...
    'PWM data size mismatch');

% ตรวจสอบว่ามีข้อมูลสำหรับคำนวณแต่ละช่วง
for k = 1:13
    t1 = (k-1)*10 + 5;
    t2 = k*10;

    if ~any(time >= t1 & time < t2) || ...
       ~any(time_I >= t1 & time_I < t2)

        error('Missing data at PWM level %d', k);
    end
end

%% ===================== CREATE FOLDER =====================

mkdir(folder);

% Save Raw Simulink Data
save(fullfile(folder,'Raw_Data.mat'),'out');

%% ===================== RAW DATA TABLE =====================

% ใช้เวลา Speed เป็นแกนเวลาอ้างอิง
% Interpolate Current และ PWM ให้ตรงกัน

[tI_unique, idxI] = unique(time_I, 'stable');
[tP_unique, idxP] = unique(time_pwm, 'stable');

current_sync = interp1( ...
    tI_unique, current(idxI), time, ...
    'linear', NaN);

PWM_sync = interp1( ...
    tP_unique, PWM(idxP), time, ...
    'previous', NaN);

Raw_Table = table( ...
    time, speed, current_sync, PWM_sync, ...
    'VariableNames', ...
    {'Time_s','Speed_rpm','Current_A','PWM_percent'});

writetable(Raw_Table, ...
    fullfile(folder,'PWM_Raw_Table.csv'));

%% ===================== FIGURE 1 =====================
% Motor Speed vs Time

fig1 = figure('Name','Motor Speed vs Time', ...
    'Color','w','Position',[100 100 850 450]);

plot(time, speed, 'b', 'LineWidth',1.5);

xlabel('Time (s)');
ylabel('Motor Speed (rpm)');
title('Motor Speed vs Time');

grid on;
xlim([0 130]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig1,fullfile(folder, ...
    'Fig1_Speed_vs_Time.fig'));

exportgraphics(fig1,fullfile(folder, ...
    'Fig1_Speed_vs_Time.png'), ...
    'Resolution',300);

%% ===================== FIGURE 2 =====================
% Motor Current vs Time

fig2 = figure('Name','Motor Current vs Time', ...
    'Color','w','Position',[100 100 850 450]);

plot(time_I, current, 'r', 'LineWidth',1.5);

xlabel('Time (s)');
ylabel('Motor Current (A)');
title('Motor Current vs Time');

grid on;
xlim([0 130]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig2,fullfile(folder, ...
    'Fig2_Current_vs_Time.fig'));

exportgraphics(fig2,fullfile(folder, ...
    'Fig2_Current_vs_Time.png'), ...
    'Resolution',300);

%% ===================== FIGURE 3 =====================
% PWM Duty Cycle vs Time

fig3 = figure('Name','PWM Duty Cycle vs Time', ...
    'Color','w','Position',[100 100 850 450]);

stairs(time_pwm,PWM,'k','LineWidth',1.5);

xlabel('Time (s)');
ylabel('PWM Duty Cycle (%)');
title('PWM Duty Cycle vs Time');

grid on;
xlim([0 130]);
ylim([-5 105]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig3,fullfile(folder, ...
    'Fig3_PWM_vs_Time.fig'));

exportgraphics(fig3,fullfile(folder, ...
    'Fig3_PWM_vs_Time.png'), ...
    'Resolution',300);

%% ===================== AVERAGE DATA =====================

levels = (0:12)';
PWM_levels = levels / 12 * 100;

avg_speed = zeros(13,1);
avg_current = zeros(13,1);

std_speed = zeros(13,1);
std_current = zeros(13,1);

for k = 1:13

    % ใช้ข้อมูล 5 วินาทีสุดท้ายของแต่ละ PWM
    t1 = (k-1)*10 + 5;
    t2 = k*10;

    idx_w = time >= t1 & time < t2;
    idx_I = time_I >= t1 & time_I < t2;

    % Average
    avg_speed(k) = mean(speed(idx_w),'omitnan');
    avg_current(k) = mean(current(idx_I),'omitnan');

    % Standard Deviation
    std_speed(k) = std(speed(idx_w),'omitnan');
    std_current(k) = std(current(idx_I),'omitnan');

end

%% ===================== RESULT TABLE =====================

Result = table( ...
    PWM_levels, avg_speed, avg_current, ...
    std_speed, std_current, ...
    'VariableNames', ...
    {'PWM_percent','Speed_rpm','Current_A', ...
     'Speed_SD','Current_SD'});

disp(' ');
disp('========== EXPERIMENT RESULTS ==========');
disp(Result);

writetable(Result, ...
    fullfile(folder,'PWM_Results.csv'));

save(fullfile(folder,'Summary_Data.mat'), ...
    'Result','Raw_Table');

%% ===================== FIGURE 4 =====================
% PWM vs Average Speed

fig4 = figure('Name','PWM vs Average Speed', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(PWM_levels,avg_speed,std_speed, ...
    '-ob','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','b');

xlabel('PWM Duty Cycle (%)');
ylabel('Average Motor Speed (rpm)');
title('PWM Duty Cycle vs Average Motor Speed');

grid on;
xlim([0 100]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig4,fullfile(folder, ...
    'Fig4_PWM_vs_Speed.fig'));

exportgraphics(fig4,fullfile(folder, ...
    'Fig4_PWM_vs_Speed.png'), ...
    'Resolution',300);

%% ===================== FIGURE 5 =====================
% PWM vs Average Current

fig5 = figure('Name','PWM vs Average Current', ...
    'Color','w','Position',[100 100 850 450]);

errorbar(PWM_levels,avg_current,std_current, ...
    '-or','LineWidth',1.5, ...
    'MarkerSize',6,'MarkerFaceColor','r');

xlabel('PWM Duty Cycle (%)');
ylabel('Average Motor Current (A)');
title('PWM Duty Cycle vs Average Motor Current');

grid on;
xlim([0 100]);

set(gca,'FontName','Times New Roman', ...
    'FontSize',12,'LineWidth',1);

savefig(fig5,fullfile(folder, ...
    'Fig5_PWM_vs_Current.fig'));

exportgraphics(fig5,fullfile(folder, ...
    'Fig5_PWM_vs_Current.png'), ...
    'Resolution',300);

%% ===================== FINISH =====================

fprintf('\n===================================\n');
fprintf('ROUND %d COMPLETED\n',round_num);
fprintf('All data and figures saved.\n');
fprintf('Folder: %s\n',fullfile(pwd,folder));
fprintf('===================================\n');
