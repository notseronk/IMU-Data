clear
clc

%                                                                                              
%      mmmmmm   mmm  mmm  mmmmmm      mmmm    mmmmmm    mmmmmmmm     mm     mmm   mm  mmmmmmmm 
%      ""##""   ###  ###  ##""""#m   ##""##   ##""""##  """##"""    ####    ###   ##  """##""" 
%        ##     ########  ##    ##  ##    ##  ##    ##     ##       ####    ##"#  ##     ##    
%        ##     ## ## ##  ######"   ##    ##  #######      ##      ##  ##   ## ## ##     ##    
%        ##     ## "" ##  ##        ##    ##  ##  "##m     ##      ######   ##  #m##     ##    
%      mm##mm   ##    ##  ##         ##mm##   ##    ##     ##     m##  ##m  ##   ###     ##    
%      """"""   ""    ""  ""          """"    ""    """    ""     ""    ""  ""   """     ""    
%
% You need MATLAB's "Vehicle Network Toolbox" to run this script.
% (Don't panic, it's included in your UoN license, so go install the Add-On now)
%









%% 
% First, we import the data.
%
% The data is in the form of a ~100MB MF4 file.
% 
% MF4 is a variant of ASAMMDF:
%   ASAM: Association for Standardisation and Automation of Measuring Systems
%    MDF: Measurement Data Format
%
% MF4 is the format which the CANEdge datalogger on the car logs in, so that's what we have to
% deal with.
% I've processed the 4 files of raw data which make up the endurance run at
% Silverstone (roughly 14:05 - 16:30 on 19th July 2026) into this single
% datastore object.
%
% We must use the `mdfDatastore` function because the data, when
% uncompressed, is so unbelievably huge that it will crash most programs,
% including Excel.
%
Jubilee_161126_data = mdfDatastore("Jubilee 16.11.26 DryCombined.mf4");

%%
% The silverstone_data object (a MATLAB MDFDatastore object) has one main
% field you're interested in: `ChannelGroups`
%
% In an MF4 file, the `ChannelGroups` contain a data channel (for example,
% temperature sensor readings) and their associated timestamps (so you know
% when each reading was taken.
%
% In this case, `silverstone_data.ChannelGroups` is a table with 13
% columns, which you can access either by name:
%
%   ```
%   silverstone_data.ChannelGroups.AcquisitionName
%   ```
%
% ... or by their column number:
%
%   ```
%   silverstone_data.ChannelGroups(:,2)
%   ```
%
% The columns you're most interested are 1 an 3
%   1. Group Number - The numeric ID which MATLAB uses to identify each channel group
%   3. Comment      - The human-readable version of (1)
%
numbers = Jubilee_161126_data.ChannelGroups{:, 1};
comments = Jubilee_161126_data.ChannelGroups{:, 3};
comments = extractBetween(string(comments), "message ", " 0x");

fprintf("\n~~ All the available Channel Groups are: ~~\n\n");
disp([numbers, comments]);





%%
% By looking at the name, you can know what's in each packet.
%
% For example, any packets starting with `G1_AMS_BMSTEMP` all contain
% Temperatures (TEMP) read from the Battery Management System (BMS).
%
% Similarly, the left/right inverters send general telemetry (TEL) data in
% the packet families `G0_INVLEFT_TEL` and `G0_INVRIGHT_TEL`.
%
%
%

% I know that G0_INVRIGHT_TEL_PDO1 contains an RPM measurement, so I look
% at the list of GroupNumber/Comment printed in the last stage and select
% ChannelGroup (2)
Jubilee_161126_data.SelectedChannelGroupNumber = 60; % <- You can change this!
example_data = read(Jubilee_161126_data);

column_names = example_data.Properties.VariableNames;
fprintf("\n~~ GroupNumber (%d) contains the signals: ~~\n\n", Jubilee_161126_data.SelectedChannelGroupNumber);
disp(column_names);




%
% A summary of the available families is:
%
% Left Inverter/Motor Telemetry Data
%   G0_INVLEFT_TEL_PDO1 - Status, Faults, RPM, Torque output
%   G0_INVLEFT_TEL_PDO2 - Phase current, DC voltage, battery current, cutback flags
%   G0_INVLEFT_TEL_PDO3 - Ud, Uq, Id, Iq
%   G0_INVLEFT_TEL_PDO4 - Target Id, Target Iq, Motor celsius, Heatsink celsius (not connected)
% 
% Right Inverter/Motor Telemetry Data
%   G0_INVRIGHT_TEL_PDO1 - Same as left inverter
%   G0_INVRIGHT_TEL_PDO2 - Same as left inverter
%   G0_INVRIGHT_TEL_PDO3 - Same as left inverter
%   G0_INVRIGHT_TEL_PDO4 - Same as left inverter
%
% Inverter Commands (via H-Protocol)
%   HPROT_HVLP20_REARLEFT_HC1 - Drive torque limit, control word, torque demand
%   HPROT_HVLP20_REARLEFT_HC2 - Fore/Backward speed limits, Regen torque limit
%   HPROT_HVLP20_REARLEFT_HC3 - Volt cap target, recharge/discharge current limits
% 
%   HPROT_HVLP20_REARRIGHT_HC1 - same as left inverter
%   HPROT_HVLP20_REARRIGHT_HC2 - same as left inverter
%   HPROT_HVLP20_REARRIGHT_HC3 - same as left inverter
% 
% Vehicle Controller Telemetry
%   G0_ECU_TEL_FAULT - fault severity, category, code and optional data
%   G0_ECU_TEL_PDO1 - Accelerator, brake, steering sensors
%   G0_ECU_TEL_PDO2 - Left/Right torque demands, accelerometer X/Y
%   G0_ECU_TEL_PDO3 - Accelerometer Z, Gyro pitch/roll/yaw
%   G0_ECU_TEL_PDO4 - Fault categories, last fault code, HVIL IN and TERM
%   G0_ECU_TEL_PDO5 - Raw ADC - brake, APP1, APP2, steering
% 
% Accumulator Management System (AMS)
%   G1_AMS_INCIDENTS        - Bitmask of incidents (warnings, errors and fatal errors) currently active on the AMS.
%   G1_AMS_BMSTEMP_xxx_yyy  - Temperature data (in Celsius) for the cells in the range xxx to yyy
%   G1_AMS_BMSVOLT_xxx_yyy  - Voltage data (in Volts) for the cells in the range xxx to yyy
%   G1_AMS_PRECHARGE        - State (completion/failure) of the AMS precharge circuit
%   G1_AMS_TSMON_1          - 60v/95% detector, AIR+/AIR-/PRECHARGE states
%   G1_AMS_FAN_RPM          - RPM of AMS fans
%   G1_AMS_CURRENT_1        - Amperes, coulomb counting and sensor voltages
%   G1_AMS_SDC_1            - HV requests, fault line status, HVIL state
%   G1_AMS_SELFMON_1        - AIR power monitors (not connected)
% 




%%                                                                          
%     mmmmmmmm  mmm  mmm     mm     mmm  mmm  mmmmmm    mm        mmmmmmmm 
%     ##""""""   ##mm##     ####    ###  ###  ##""""#m  ##        ##"""""" 
%     ##          ####      ####    ########  ##    ##  ##        ##       
%     #######      ##      ##  ##   ## ## ##  ######"   ##        #######  
%     ##          ####     ######   ## "" ##  ##        ##        ##       
%     ##mmmmmm   ##  ##   m##  ##m  ##    ##  ##        ##mmmmmm  ##mmmmmm 
%     """"""""  """  """  ""    ""  ""    ""  ""        """"""""  """""""" 
%
% Here, I'm going to plot the motor's speed throughout the race, and then
% show the speed difference between them.
%


% First, we read the ChannelGroups out of the dataset

Jubilee_161126_data.SelectedChannelGroupNumber = 1;
G0_INVLEFT_TEL_PDO1_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 2;
G0_INVRIGHT_TEL_PDO1_data = read(Jubilee_161126_data);

% Next, we extract the individual channels we want



time_left1 = G0_INVLEFT_TEL_PDO1_data.time;
rpm_left = G0_INVLEFT_TEL_PDO1_data.speed_rpm;

time_right1 = G0_INVRIGHT_TEL_PDO1_data.time;
rpm_right = G0_INVRIGHT_TEL_PDO1_data.speed_rpm;



% Remember to apply the 1:14 speed ratio from the gearboxes

GEARBOX_SPEED_REDUCTION_RATIO = (1/14);

rpm_left = rpm_left * GEARBOX_SPEED_REDUCTION_RATIO;
rpm_right = rpm_right * GEARBOX_SPEED_REDUCTION_RATIO;

% First, we plot the difference between the motors
%
% Flip them both to be positive, then take the difference between them
% Note the sample times are slightly different, so we need to interpolate

rpm_left_corrected = -rpm_left; 
rpm_right_interp = interp1(time_right1, rpm_right, time_left1, 'linear', 'extrap');
rpm_difference = rpm_left_corrected - rpm_right_interp;

figure;

plot(time_left1, rpm_difference, 'DisplayName', 'Left - Right RPM Difference');

xlabel('Time (s)');
ylabel('RPM Difference (+ve = left faster; -ve = right faster)');
title('Motor Speed Difference');
legend('Location', 'best');
grid on;

% Now, we plot both motors over the whole race

figure;

plot(time_left1, rpm_left, 'DisplayName', 'Left Motor');
hold on;
plot(time_right1, rpm_right, 'DisplayName', 'Right Motor');

xlabel('Time (s)');
ylabel('Speed (RPM)');
title('Left vs Right Motor Speed');
legend('Location', 'northwest');
grid on;

hold off;

%%                                                                          
%     mmmmmmmm  mmm  mmm     mm     mmm  mmm  mmmmmm    mm        mmmmmmmm 
%     ##""""""   ##mm##     ####    ###  ###  ##""""#m  ##        ##"""""" 
%     ##          ####      ####    ########  ##    ##  ##        ##       
%     #######      ##      ##  ##   ## ## ##  ######"   ##        #######  
%     ##          ####     ######   ## "" ##  ##        ##        ##       
%     ##mmmmmm   ##  ##   m##  ##m  ##    ##  ##        ##mmmmmm  ##mmmmmm 
%     """"""""  """  """  ""    ""  ""    ""  ""        """"""""  """""""" 
%
% Here, I'm going to plot the motor's speed throughout the race, and then
% show the speed difference between them.
%

% Get torque demand

Jubilee_161126_data.SelectedChannelGroupNumber = 62;
HPROT_HVLP20_REARLEFT_HC1_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 63;
HPROT_HVLP20_REARRIGHT_HC1_data = read(Jubilee_161126_data);

% First, we read the ChannelGroups out of the dataset

Jubilee_161126_data.SelectedChannelGroupNumber = 1;
G0_INVLEFT_TEL_PDO1_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 2;
G0_INVRIGHT_TEL_PDO1_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 3;
G0_ECU_TEL_PDO1_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 5;
G0_INVLEFT_TEL_PDO2_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 6;
G0_INVRIGHT_TEL_PDO2_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 11;
G0_INVLEFT_TEL_PDO4_data = read(Jubilee_161126_data);

Jubilee_161126_data.SelectedChannelGroupNumber = 12;
G0_INVRIGHT_TEL_PDO4_data = read(Jubilee_161126_data);

% Luke wanted some data

Jubilee_161126_data.SelectedChannelGroupNumber = 60;
G1_AMS_SDC_1_data = read(Jubilee_161126_data);

% Next, we extract the individual channels we want

% Luke needed this data sorted

HV_request = G1_AMS_SDC_1_data.request_hv_active;
HV_request_time = G1_AMS_SDC_1_data.time;

double_time_left = HPROT_HVLP20_REARLEFT_HC1_data.time;
double_time_right = HPROT_HVLP20_REARRIGHT_HC1_data.time;
ECU_time = G0_ECU_TEL_PDO1_data.time;

% Extract DC link Voltage and battery/phase current 

phase_current_right = G0_INVRIGHT_TEL_PDO2_data.abs_phase_current;
phase_current_left = G0_INVLEFT_TEL_PDO2_data.abs_phase_current;

battery_current_right = G0_INVRIGHT_TEL_PDO2_data.battery_current;
battery_current_left = G0_INVLEFT_TEL_PDO2_data.battery_current;

DC_Link_right = G0_INVRIGHT_TEL_PDO2_data.dc_link_voltage;
DC_Link_left = G0_INVLEFT_TEL_PDO2_data.dc_link_voltage;

% Extract Torque Demand

torque_demand_left = HPROT_HVLP20_REARLEFT_HC1_data.hvlp20_torque_demand;
torque_demand_right = HPROT_HVLP20_REARRIGHT_HC1_data.hvlp20_torque_demand;

% Extract Brake, Accel, Steering

brake = G0_ECU_TEL_PDO1_data.brake;
app = G0_ECU_TEL_PDO1_data.app;
steering = G0_ECU_TEL_PDO1_data.steering;

% time_left = G0_INVLEFT_TEL_PDO1_data.time;
rpm_left = G0_INVLEFT_TEL_PDO1_data.speed_rpm;
torque_left = G0_INVLEFT_TEL_PDO1_data.torque;


% time_right = G0_INVRIGHT_TEL_PDO1_data.time;
rpm_right = G0_INVRIGHT_TEL_PDO1_data.speed_rpm;
torque_right = G0_INVRIGHT_TEL_PDO1_data.torque;

time_left4 = G0_INVLEFT_TEL_PDO4_data.time;
heatsink_left = G0_INVLEFT_TEL_PDO4_data.heatsink_celsius;
motor_left = G0_INVLEFT_TEL_PDO4_data.motor_celsius;

time_right4 = G0_INVRIGHT_TEL_PDO4_data.time;
heatsink_right = G0_INVRIGHT_TEL_PDO4_data.heatsink_celsius;
motor_right = G0_INVRIGHT_TEL_PDO4_data.motor_celsius;

% Converting rpm to rads-1 and calculating mechanical power

rad_rpm_left = rpm_left*(2*pi()/60);
rad_rpm_right = rpm_right*(2*pi()/60);

mech_power_left = rad_rpm_left.*torque_left;
mech_power_right = rad_rpm_right.*torque_right;

% Remember to apply the 1:14 speed ratio from the gearboxes

% GEARBOX_SPEED_REDUCTION_RATIO = (1/14);

% rpm_left = rpm_left * GEARBOX_SPEED_REDUCTION_RATIO;
% rpm_right = rpm_right * GEARBOX_SPEED_REDUCTION_RATIO;

% First, we plot the difference between the motors
%
% Flip them both to be positive, then take the difference between them
% Note the sample times are slightly different, so we need to interpolate

% rpm_left_corrected = -rpm_left; 
% rpm_right_interp = interp1(time_right, rpm_right, time_left, 'linear', 'extrap');
% rpm_difference = rpm_left_corrected - rpm_right_interp;

% figure;
% 
% plot(time_left, rpm_difference, 'DisplayName', 'Left - Right RPM Difference');
% 
% xlabel('Time (s)');
% ylabel('RPM Difference (+ve = left faster; -ve = right faster)');
% title('Motor Speed Difference');
% legend('Location', 'best');
% grid on;

%% Now, we plot both motors over the whole race

figure;

plot(time_left4, heatsink_left, 'DisplayName', 'Left Inverter');
hold on;
plot(time_left4, motor_left, 'DisplayName', 'Left Motor');
plot(time_right4, motor_right, 'DisplayName', 'Right Motor');
plot(time_right4, heatsink_right, 'DisplayName', 'Right Inverter')

xlabel('Time (s)');
ylabel('Temp (C)');
title('Motor and inverter Temps');
legend('Location', 'northwest');
grid on;

hold off;

%% Plot Power Graph

figure;

plot(time_left1, mech_power_left, 'DisplayName',"Mech Left Power")
hold on;
plot(time_right1, -mech_power_right, 'DisplayName',"Mech Right Power")
hold off;
legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Power (W)');
title('Output Powers');

[smallest, ~] = size(mech_power_right);

mech_power_total = mech_power_left(1:smallest) + mech_power_right(1:smallest);
mech_power_difference = mech_power_left(1:smallest) - mech_power_right(1:smallest);

figure;
plot(time_right1, mech_power_total, 'DisplayName',"Total Power L+R")
hold on;
plot(time_right1, mech_power_difference, 'DisplayName',"Power Difference L-R")
hold off;
legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Power (W)');
title('Power Difference and Total');

total_mech_power_difference = mean(mech_power_difference)*time_right1(end);

%% torque demand vs delivered 

figure;

hold on;

% No Torque demand data found
plot(time_right1, torque_right, 'DisplayName',"Torque Right")
plot(double_time_right, torque_demand_right, 'DisplayName',"Torque Demand Right")
plot(time_left1, torque_left, 'DisplayName',"Torque Right")
plot(double_time_left, torque_demand_left, 'DisplayName',"Torque Demand Right")

hold off;

legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Torque (Nm)');
title('Torque demand  vs. given');

%% Accel, Brake, Steering Plots

figure;

% plot(app(15000:50000), 'DisplayName',"Accelerator")
plot(ECU_time, app, 'DisplayName',"Accelerator")

legend('Location', 'northwest');
xlabel('Not Time (s)');
ylabel('%');
title('Accel Pedal %');

figure;

% plot(brake(15000:50000),'DisplayName',"Brake")
plot(ECU_time, brake,'DisplayName',"Brake")

legend('Location', 'northwest');
xlabel('Not Time (s)');
ylabel('%');
title('Brake Pedal %');
figure;

% plot(steering(15000:50000),'DisplayName',"Steering Angle")
plot(ECU_time, steering,'DisplayName',"Steering Angle")

legend('Location', 'northwest');
xlabel('Not Time (s)');
ylabel('Degrees');
title('Steering Angle');


%% Plot Battery Currents

time_right2 = G0_INVRIGHT_TEL_PDO2_data.time;
time_left2 = G0_INVLEFT_TEL_PDO2_data.time;

figure;

hold on;

plot(time_right2, battery_current_right,'DisplayName',"Battery Current Right")
plot(time_left2, battery_current_left,'DisplayName',"Battery Current Left")

hold off;

legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Amps (A)');
title('Battery Current Comparison');

[smallest, ~] = size(battery_current_right);

battery_current_total = battery_current_left(1:smallest) + battery_current_right(1:smallest);

figure;

plot(time_right2, battery_current_total,'DisplayName',"Total Battery Current")
legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Amps (A)');
title('Total Battery Current');

EV_power_left = DC_Link_left.*battery_current_left;
EV_power_right = DC_Link_right.*battery_current_right;

%% Compare Phase currents 

figure;

hold on;

plot(time_right2, phase_current_right,'DisplayName',"Phase Current Right")
plot(time_left2, phase_current_left,'DisplayName',"Phase Current Left")

hold off;

legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Amps (A)');
title('Phase Current Comparison');

[smallest, ~] = size(phase_current_right);

phase_current_total = phase_current_left(1:smallest) + phase_current_right(1:smallest);

figure;

plot(time_right2, phase_current_total,'DisplayName',"Total Phase Current")
legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Amps (A)');
title('Total Phase Current');

%% Battery currents cont.

EV_Power = battery_current_total.*DC_Link_right;

figure;

plot(time_right2, EV_Power,'DisplayName',"Total EV Power")
legend('Location', 'northwest');
xlabel('Time (s)');
ylabel('Watts (W)');
title('Total EV Power');
