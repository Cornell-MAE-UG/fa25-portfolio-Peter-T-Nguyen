%% MAE 3270 - Torque Wrench Design
% All calculations use inches, lbf, psi and ksi where indicated.
% Improved material inputs from supplied Granta screenshots.
% 4340 properties and price are from the supplied Granta data.
% The analytical model and normal-stress FEM checks are screening calculations.
% Beam model does not validate the square drive or local stress concentrations.
clear; clc;

%% Loading and requirements
T = 600;            % Rated torque (in-lbf)
a = 0.04;           % Assumed crack depth (in)
Y = 1.12;           % Approximate edge-crack geometry factor
req = [1, 2, 2, 1.5]; % Min deflection, strength SF, fracture SF, fatigue SF

%% Material properties
% Columns: E (psi), strength (psi), KIC (psi*sqrt(in)),
% fatigue strength at 10^5 cycles R=-1 (psi), density (lb/in^3), cost ($/lb)
M42 = [32e6, 370e3, 15e3, 150e3, 0.29, 6];
% 4340 Q&T: use room-temperature E and conservative strength bounds.
E4340 = 29.8e6;    % Granta at 73.4 F (psi)
Sy4340 = 217e3;    % Lower bound (psi)
KIC4340 = 71.9e3;  % Lower bound (psi*sqrt(in))
Sf4340 = 104e3;    % Lower bound, 10^5 cycles, R=-1 (psi)
rho4340 = 0.283;   % Midpoint (lb/in^3)
price4340 = mean([0.630, 0.889]); % Granta price midpoint ($/lb)
steel4340 = [E4340, Sy4340, KIC4340, Sf4340, rho4340, price4340];

%% Baseline design
% Dimensions are [L, h, b] in inches.
baseline = evaluate(16, 0.45, 0.50, M42, T, a, Y, req);
fprintf('\nBASELINE DESIGN: M42 STEEL\n');
disp(baseline);

%% Governing nominal beam stress limit
stress_limits = [Sy4340/req(2), KIC4340/(req(3)*Y*sqrt(pi*a)), Sf4340/req(4)];
[allowable_stress,limiting_idx] = min(stress_limits);
criteria = {'Yield','Fracture','Fatigue'};
fprintf('\n4340 ALLOWABLE NOMINAL STRESSES (ksi)\n');
for j = 1:numel(criteria)
    fprintf('%s: %.3f ksi\n',criteria{j},stress_limits(j)/1000);
end
fprintf('Governing criterion: %s (%.3f ksi)\n',criteria{limiting_idx},allowable_stress/1000);

%% Parameter sweep: maximize deflection subject to beam constraints
% Bounds are chosen for this design study, not specified by the assignment.
L_range = 12:0.25:24;       % Load arm length (in)
h_range = 0.250:0.050:0.600; % Handle width (in)
b = 0.50;                  % Fixed handle thickness (in)

% Vectorized evaluation of all length-width combinations.
[LL, HH] = ndgrid(L_range,h_range);
L = LL(:); h = HH(:);
B = b*ones(size(L));
E = steel4340(1); Sy = steel4340(2); KIC = steel4340(3);
Sf = steel4340(4); rho = steel4340(5); cost_per_lb = steel4340(6);
P = T./L;
I = B.*h.^3/12;
sigma = T.*(h/2)./I;
delta = P.*L.^3./(3*E.*I);
Xo = Sy./sigma;
XK = KIC./(Y.*sigma.*sqrt(pi*a));
XS = Sf./sigma;
weight = rho.*B.*h.*L;
cost = weight.*cost_per_lb;
sensitivity = delta/T;
pass = delta >= req(1) & Xo >= req(2) & XK >= req(3) & XS >= req(4);
results = table(L,h,B,P,sigma/1000,delta,Xo,XK,XS,weight,cost,sensitivity,pass, ...
    'VariableNames',baseline.Properties.VariableNames);
feasible = results(results.Pass,:);
fprintf('\n4340 PARAMETER SWEEP\n');
fprintf('Length: %.2f to %.2f in; step %.2f in\n',L_range(1),L_range(end),L_range(2)-L_range(1));
fprintf('Width: %.3f to %.3f in; step %.3f in\n',h_range(1),h_range(end),h_range(2)-h_range(1));
fprintf('Thickness: %.3f in\n',b);
fprintf('Total designs: %d; feasible beams: %d\n',height(results),height(feasible));
fprintf('\nHIGHEST-DEFLECTION FEASIBLE BEAM IN SWEEP\n');
if isempty(feasible)
    best = feasible;
    fprintf('No feasible beam found. Adjust material or dimensions.\n');
else
    [~,idx] = max(feasible.Deflection_in);
    best = feasible(idx,:);
    disp(best);
    fprintf('Beam constraints only: local drive stresses must be checked in FEM.\n');
    fprintf('Deflection with upper-bound E = 30.5 Mpsi: %.4f in\n',best.Deflection_in*E/30.5e6);
    if best.h_in < 0.375
        fprintf('Handle narrower than square drive: use a wider head and smooth transition.\n');
    end
end

%% Nominal square-drive torsion check (separate from beam criteria)
d = 0.375; % Square drive side length (in)
tau = T/(0.208*d^3); % Approximate maximum torsional shear stress (psi)
vm = sqrt(3)*tau;    % Pure shear von Mises stress (psi)
fprintf('\nNOMINAL SQUARE DRIVE CHECK (4340)\n');
fprintf('Maximum shear stress: %.2f ksi\n',tau/1000);
fprintf('Von Mises stress: %.2f ksi\n',vm/1000);
fprintf('Nominal yield SF: %.3f\n',steel4340(2)/vm);
fprintf('Approx. equivalent stress fatigue SF: %.3f\n',steel4340(4)/vm);
if steel4340(4)/vm < req(4)
    fprintf('WARNING: nominal drive fails approximate equivalent-stress fatigue criterion.\n');
end
fprintf('Drive root stress concentrations and mixed-mode fracture require separate analysis.\n');

%% Final CAD mass and material cost (excluding stock waste and processing)
Vcad = 4.407; % in^3, from final CAD model
Wcad = rho4340*Vcad;
Ccad = Wcad*price4340;
fprintf('\nFINAL CAD ECONOMICS\n');
fprintf('Volume: %.3f in^3; weight: %.3f lb; material cost: $%.2f\n',Vcad,Wcad,Ccad);

%% Reported FEM results (entered from ANSYS, not calculated by this script)
base_FEM_stress = 96.156e3; % psi, overall maximum normal stress
base_FEM_handle = 34.520e3; % psi, probed handle normal stress
base_FEM_delta = 0.4667; % in
final_FEM_stress = 67.630e3; % psi, overall maximum normal stress
final_FEM_delta = 2.1187; % in, assumed at load point
FEM_Xo = Sy4340/final_FEM_stress;
FEM_XK = KIC4340/(Y*final_FEM_stress*sqrt(pi*a));
FEM_XS = Sf4340/final_FEM_stress;
fprintf('\nFEM-BASED NORMAL-STRESS SCREENING (4340)\n');
fprintf('Deflection: %.4f in; sensitivity: %.6f in/(in-lbf)\n',final_FEM_delta,final_FEM_delta/T);
fprintf('Strength SF: %.3f; fracture SF: %.3f; fatigue SF: %.3f\n',FEM_Xo,FEM_XK,FEM_XS);
fprintf('Meets simplified criteria: %d\n',all([final_FEM_delta,FEM_Xo,FEM_XK,FEM_XS]>=req));
fprintf('FEM deflection increase over baseline: %.1f%%\n',100*(final_FEM_delta/base_FEM_delta-1));
fprintf('FEM peak normal stress reduction: %.1f%%\n',100*(1-final_FEM_stress/base_FEM_stress));
fprintf('This is not a full multiaxial yield, fatigue, or fracture assessment.\n');

%% Local calculation function
function r = evaluate(L,h,b,mat,T,a,Y,req)
    E = mat(1); strength = mat(2); KIC = mat(3);
    Sf = mat(4); rho = mat(5); cost_per_lb = mat(6);
    P = T/L;
    I = b*h^3/12;
    sigma = T*(h/2)/I;
    delta = P*L^3/(3*E*I);
    K = Y*sigma*sqrt(pi*a);
    Xo = strength/sigma;
    XK = KIC/K;
    XS = Sf/sigma;
    weight = rho*b*h*L;
    cost = weight*cost_per_lb;
    sensitivity = delta/T;
    pass = all([delta,Xo,XK,XS] >= req);
    r = table(L,h,b,P,sigma/1000,delta,Xo,XK,XS,weight,cost,sensitivity,pass, ...
        'VariableNames',{'L_in','h_in','b_in','Force_lbf','Stress_ksi', ...
        'Deflection_in','Strength_SF','Fracture_SF','Fatigue_SF', ...
        'Weight_lb','Cost_USD','Sensitivity_in_per_inlbf','Pass'});
end
