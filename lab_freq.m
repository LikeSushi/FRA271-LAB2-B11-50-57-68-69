%% LAB 2.1 - Experiment 3.2: PWM Frequency x Duty Cycle
% Run Simulink first (391 s), then run this script.
% Requires Timeseries: out.w, out.I, out.pwm.
% Optional Timeseries: out.pwm_freq (recommended, command logged in Simulink).
% Schedule: 500 / 2000 / 10000 Hz, each for 130 s.
% Within each frequency: command 0..12, each for 10 s (duty 0..100%).

clc;

%% ===================== SETTINGS =====================
round_num = 3;                   % Change to 2 or 3 for repeat measurements
main_folder = 'FREQ_Experiment_3';
folder = fullfile(main_folder, sprintf('FREQ_Round_%d', round_num));
frequencies = [500 2000 10000]; % Hz
levels = 0:12;
seconds_per_level = 10;
seconds_per_freq = numel(levels)*seconds_per_level;  % 130 s
experiment_time = numel(frequencies)*seconds_per_freq; % 390 s

if exist(folder,'dir')
    error('Folder already exists: %s. Change round_num or main_folder.',folder);
end
if ~exist('out','var')
    error('Variable out is missing. Run Simulink before this script.');
end

%% ===================== READ SIMULINK DATA =====================
try
    tW = double(out.w.Time(:));
    speed = abs(double(out.w.Data(:)))*60/(2*pi); % rad/s -> rpm
    tI = double(out.I.Time(:));
    current = double(out.I.Data(:));             % Assumes calibrated A
    tP = double(out.pwm.Time(:));
    pwm_raw = double(out.pwm.Data(:));
catch ME
    error('Expected Timeseries out.w, out.I and out.pwm: %s',ME.message);
end
pwm_pct = pwm_raw/65535*100;

assert(numel(tW)==numel(speed) && numel(tI)==numel(current) && ...
       numel(tP)==numel(pwm_pct),'Signal time/data lengths do not match.');
assert(all(diff(tW)>=0) && all(diff(tI)>=0) && all(diff(tP)>=0), ...
       'Timestamps must be nondecreasing.');
if min([max(tW),max(tI),max(tP)]) < experiment_time - 0.1
    error(['Recording is shorter than 390 s. Run the 3.2 Simulink ' ...
           'experiment through 390 s; do not use 130 s data from 3.1.']);
end

% Preferred: log frequency command through To Workspace named pwm_freq.
% Fallback: reconstruct only the PLANNED schedule (not measured frequency).
has_freq_log = true;
try
    tF = double(out.pwm_freq.Time(:));
    freq_cmd = double(out.pwm_freq.Data(:));
    if isempty(tF) || numel(tF)~=numel(freq_cmd) || ...
            max(tF)<experiment_time-0.1
        error('pwm_freq signal is missing samples');
    end
catch
    has_freq_log = false;
    tF = [0;130;260;390];
    freq_cmd = [500;2000;10000;2000];
    warning(['out.pwm_freq not found: frequency is the PLANNED schedule, ' ...
             'not the confirmed frequency sent to the board.']);
end

fprintf('Round %d: Speed %.1f s, Current %.1f s, PWM %.1f s\n', ...
    round_num,max(tW),max(tI),max(tP));

%% ===================== SUMMARY: ALL 39 CONDITIONS =====================
nF = numel(frequencies);
nL = numel(levels);
avgSpeed = nan(nF,nL);
avgCurrent = nan(nF,nL);
sdSpeed = nan(nF,nL);
sdCurrent = nan(nF,nL);

for fi = 1:nF
    for li = 1:nL
        t0 = (fi-1)*seconds_per_freq + (li-1)*seconds_per_level;
        t1 = t0+5;   % Average last five seconds
        t2 = t0+10;

        iw = tW>=t1 & tW<t2;
        ii = tI>=t1 & tI<t2;
        ip = tP>=t1 & tP<t2;
        iF = tF>=t1 & tF<t2;
        if ~any(iw) || ~any(ii) || ~any(ip)
            error('Missing samples at %.0f - %.0f s.',t1,t2);
        end
        expectedDuty = levels(li)/12*100;
        observedDuty = median(pwm_pct(ip),'omitnan');
        if ~isfinite(observedDuty) || abs(observedDuty-expectedDuty)>1.5
            error('PWM mismatch at %.0f-%.0f s: expected %.2f%%, read %.2f%%', ...
                t1,t2,expectedDuty,observedDuty);
        end
        if has_freq_log
            if ~any(iF) || abs(median(freq_cmd(iF),'omitnan')-frequencies(fi))>1
                error('Frequency command mismatch at %.0f-%.0f s.',t1,t2);
            end
        end

        avgSpeed(fi,li) = mean(speed(iw),'omitnan');
        avgCurrent(fi,li) = mean(current(ii),'omitnan');
        sdSpeed(fi,li) = std(speed(iw),'omitnan');
        sdCurrent(fi,li) = std(current(ii),'omitnan');
    end
end

Frequency_Hz = repelem(frequencies(:),nL);
PWM_percent = repmat((levels(:)/12*100),nF,1);
Speed_rpm = reshape(avgSpeed.',[],1);
Current_A = reshape(avgCurrent.',[],1);
Speed_SD = reshape(sdSpeed.',[],1);
Current_SD = reshape(sdCurrent.',[],1);
Summary = table(Frequency_Hz,PWM_percent,Speed_rpm,Current_A, ...
    Speed_SD,Current_SD);

%% ===================== SAVE DATA =====================
mkdir(folder);
save(fullfile(folder,'Raw_Data.mat'),'out','-v7.3');
save(fullfile(folder,'Summary_Data.mat'),'Summary', ...
    'avgSpeed','avgCurrent','sdSpeed','sdCurrent','frequencies');
writetable(Summary,fullfile(folder,'FREQ_Summary.csv'));

% Interpolate to the Speed time base for a combined raw-data CSV.
[tIu,iI] = unique(tI,'stable');
[tPu,iP] = unique(tP,'stable');
[tFu,iF] = unique(tF,'stable');
currentAligned = interp1(tIu,current(iI),tW,'linear',NaN);
pwmAligned = interp1(tPu,pwm_pct(iP),tW,'previous',NaN);
freqAligned = interp1(tFu,freq_cmd(iF),tW,'previous',NaN);
RawTable = table(tW,speed,currentAligned,pwmAligned,freqAligned, ...
    'VariableNames',{'Time_s','Speed_rpm','Current_A','PWM_percent','Frequency_Hz'});
writetable(RawTable,fullfile(folder,'FREQ_Raw_Table.csv'));

%% ===================== FIGURES 1 - 4: VS TIME =====================
fig = newFig('Fig 1 - Motor Speed vs Time');
plot(tW,speed,'b','LineWidth',1.4);
xlabel('Time (s)'); ylabel('Speed (rpm)'); title('Motor Speed vs Time');
xlim([0 experiment_time]); finishFig(fig,folder,'Fig1_Speed_vs_Time');

fig = newFig('Fig 2 - Motor Current vs Time');
plot(tI,current,'r','LineWidth',1.4);
xlabel('Time (s)'); ylabel('Current (A)'); title('Motor Current vs Time');
xlim([0 experiment_time]); finishFig(fig,folder,'Fig2_Current_vs_Time');

fig = newFig('Fig 3 - PWM Duty Cycle vs Time');
stairs(tP,pwm_pct,'k','LineWidth',1.4);
xlabel('Time (s)'); ylabel('PWM Duty Cycle (%)');
title('PWM Duty Cycle vs Time');
xlim([0 experiment_time]); ylim([-5 105]);
finishFig(fig,folder,'Fig3_PWM_vs_Time');

fig = newFig('Fig 4 - PWM Frequency vs Time');
stairs(tF,freq_cmd,'k','LineWidth',1.4);
xlabel('Time (s)'); ylabel('PWM Frequency Command (Hz)');
title('PWM Frequency vs Time'); xlim([0 experiment_time]);
finishFig(fig,folder,'Fig4_Frequency_vs_Time');

%% ===================== FIGURES 5 - 6: DUTY CYCLE =====================
duties = levels/12*100;
fig = newFig('Fig 5 - PWM vs Speed'); hold on;
for fi=1:nF
    plot(duties,avgSpeed(fi,:),'-o','LineWidth',1.5, ...
        'DisplayName',sprintf('%d Hz',frequencies(fi)));
end
xlabel('PWM Duty Cycle (%)'); ylabel('Average Speed (rpm)');
title('PWM Duty Cycle vs Average Speed'); xlim([0 100]);
legend('Location','best'); finishFig(fig,folder,'Fig5_PWM_vs_Speed');

fig = newFig('Fig 6 - PWM vs Current'); hold on;
for fi=1:nF
    plot(duties,avgCurrent(fi,:),'-o','LineWidth',1.5, ...
        'DisplayName',sprintf('%d Hz',frequencies(fi)));
end
xlabel('PWM Duty Cycle (%)'); ylabel('Average Current (A)');
title('PWM Duty Cycle vs Average Current'); xlim([0 100]);
legend('Location','best'); finishFig(fig,folder,'Fig6_PWM_vs_Current');

%% ===================== FIGURES 7 - 8: FREQUENCY =====================
comparison_levels = [3 6 9 12];  % duty 25%, 50%, 75%, 100%
fig = newFig('Fig 7 - Frequency vs Speed'); hold on;
for lev = comparison_levels
    plot(frequencies,avgSpeed(:,lev+1),'-o','LineWidth',1.5, ...
        'DisplayName',sprintf('Duty %.0f%%',lev/12*100));
end
xlabel('PWM Frequency (Hz)'); ylabel('Average Speed (rpm)');
title('PWM Frequency vs Average Speed'); xticks(frequencies);
legend('Location','best'); finishFig(fig,folder,'Fig7_Frequency_vs_Speed');

fig = newFig('Fig 8 - Frequency vs Current'); hold on;
for lev = comparison_levels
    plot(frequencies,avgCurrent(:,lev+1),'-o','LineWidth',1.5, ...
        'DisplayName',sprintf('Duty %.0f%%',lev/12*100));
end
xlabel('PWM Frequency (Hz)'); ylabel('Average Current (A)');
title('PWM Frequency vs Average Current'); xticks(frequencies);
legend('Location','best'); finishFig(fig,folder,'Fig8_Frequency_vs_Current');

%% ===================== FINISH =====================
disp(Summary);
fprintf('\nSaved 8 Figures (.fig/.png), 2 CSV and 2 MAT files to:\n%s\n', ...
    fullfile(pwd,folder));
if ~has_freq_log
    fprintf('NOTE: Frequency labels are planned commands, not verified measurements.\n');
end

%% ===================== LOCAL FUNCTIONS =====================
function f = newFig(n)
    f = figure('Name',n,'Color','w','Position',[100 100 850 450]);
end
function finishFig(fig,folder,name)
    grid on;
    set(gca,'FontName','Times New Roman','FontSize',12,'LineWidth',1);
    savefig(fig,fullfile(folder,[name '.fig']));
    exportgraphics(fig,fullfile(folder,[name '.png']),'Resolution',300);
end
