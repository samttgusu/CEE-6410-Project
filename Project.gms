$Title Multi-Objective Hub Location Model (Excel Input/Output)
$onEolCom

Sets
    i           Potential hubs / S01*S49 /
    sc          Scenarios / S1_CityWide, S2_TransitConn, S3_TransitRepl /
    grid        Epsilon grid points / g0*g10 /
    active(i)   Active subset of hubs for current scenario;

Parameters
    HubData(i,*)    Raw data table read from Excel
    P(i)            Resident demand at hub i
    W(i)            Jobs access at hub i
    C_ann(i)        Annualized capital cost ($)
    O_day(i)        Daily redistribution cost ($ per day)
    in400(i)        1 if within 400m of Connect Transit stop
    out400(i)       1 if outside 400m of Connect Transit stop
    TotalCost(i)    Total annual cost per hub ($);

* -------------------------------------------------------------------------
* 1. READ DATA FROM EXCEL
* -------------------------------------------------------------------------
$call gdxxrw.exe HubData.xlsx par=HubData rng=Sheet1!A1:Q50 rdim=1 cdim=1 ignoreColumns=B,G trace=0
$ifE errorLevel<>0 $abort 'Error reading HubData.xlsx! Check file name and sheet tab.'

$gdxin HubData.gdx
$load HubData
$gdxin

* Map Excel columns (including original special-character headers)
P(i)      = HubData(i, 'Demand');
W(i)      = HubData(i, 'Jobs');
in400(i)  = HubData(i, 'within400m');
out400(i) = HubData(i, 'outside400m');
O_day(i)  = HubData(i, 'cost_redist_$/day');
C_ann(i)  = HubData(i, 'cost_ann8yr5%disc');

* Note: cost_ann8yr5%disc includes annualized redistribution costs.
* If treating them separately, change to: TotalCost(i) = C_ann(i) + (O_day(i) * 365);
TotalCost(i) = C_ann(i);

* -------------------------------------------------------------------------
* 2. MODEL FORMULATION (EPSILON-CONSTRAINT METHOD)
* -------------------------------------------------------------------------
Scalars
    Budget      Maximum annual budget ($) / 800000 /
    eps_Z2      Minimum required jobs access (epsilon RHS) / 0 /
    Z2_min      Payoff table minimum jobs
    Z2_max      Payoff table maximum jobs;

Binary Variables
    H(i)        1 if hub i is built 0 otherwise;

Variables
    Z1          Objective 1: Resident access
    Z2          Objective 2: Job access
    Z_aug       Augmented objective to avoid weakly dominated solutions;

Equations
    Obj_Z1      Maximize resident access
    Obj_Z2      Maximize job access
    Obj_Eps     Augmented epsilon-constraint objective
    BudgetCon   Annual budget limit ($800000)
    EpsCon_Z2   Epsilon lower bound constraint on Z2;

Obj_Z1..    Z1 =e= sum(active(i), P(i) * H(i));
Obj_Z2..    Z2 =e= sum(active(i), W(i) * H(i));
Obj_Eps..   Z_aug =e= Z1 + 1e-4 * Z2;

BudgetCon.. sum(active(i), TotalCost(i) * H(i)) =l= Budget;
EpsCon_Z2.. Z2 =g= eps_Z2;

Model
    MaxRes      / Obj_Z1, Obj_Z2, BudgetCon /
    MaxJobs     / Obj_Z1, Obj_Z2, BudgetCon /
    EpsModel    / Obj_Eps, Obj_Z1, Obj_Z2, BudgetCon, EpsCon_Z2 /;

* -------------------------------------------------------------------------
* 3. SOLVE SCENARIOS & GENERATE PARETO FRONTIER
* -------------------------------------------------------------------------
Parameters
    Results(sc, grid, *)    Pareto frontier summary
    BuiltHubs(sc, grid, i)  Selected hubs per Pareto solution;

Loop(sc,
    active(i) = no;
    if(sameas(sc, 'S1_CityWide'),    active(i) = yes; );
    if(sameas(sc, 'S2_TransitConn'), active(i) = (in400(i) = 1); );
    if(sameas(sc, 'S3_TransitRepl'), active(i) = (out400(i) = 1); );

    H.fx(i)$(not active(i)) = 0;
    H.lo(active(i)) = 0;
    H.up(active(i)) = 1;

* 1. Solve for Max Z1 (Residents) to get Z2 nadir
    Solve MaxRes using MIP maximizing Z1;
    Z2_min = Z2.l;

* 2. Solve for Max Z2 (Jobs) to get Z2 utopia
    Solve MaxJobs using MIP maximizing Z2;
    Z2_max = Z2.l;

* 3. Step through epsilon grid points
    Loop(grid,
        eps_Z2 = Z2_min + (ord(grid) - 1) / (card(grid) - 1) * (Z2_max - Z2_min);
        Solve EpsModel using MIP maximizing Z_aug;

        Results(sc, grid, 'Target_Z2')   = eps_Z2;
        Results(sc, grid, 'Residents')   = Z1.l;
        Results(sc, grid, 'Jobs')        = Z2.l;
        Results(sc, grid, 'Total_Cost')  = sum(active(i), TotalCost(i) * H.l(i));
        Results(sc, grid, 'Num_Hubs')    = sum(active(i), H.l(i));
        BuiltHubs(sc, grid, i)$active(i) = round(H.l(i));
    );
);


Option Results:2:2:1, BuiltHubs:0:2:1;
Display Results, BuiltHubs;

* -------------------------------------------------------------------------
* 4. EXPORT RESULTS BACK TO EXCEL (Results.xlsx)
* -------------------------------------------------------------------------
execute_unload 'Results.gdx', Results, BuiltHubs;
execute 'gdxxrw.exe Results.gdx par=Results rng=Summary!A1 par=BuiltHubs rng=SelectedHubs!A1';