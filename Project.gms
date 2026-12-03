$ontext
CEE 6410 Fall 2026
December 02, 2026

Samuel Torgersen-Gonzalez
s.torgersen-gonzalez@usu.edu
Talha Quddoos
talha.quddoos@usu.edu
$offtext

$Title Optimal Placement of Micromobility Stations and Shared Vehicles

* ==============================================================================
* 1. SETS & INDICES
* ==============================================================================
Sets
    i       "Candidate micromobility hub sites" / site1*site49 /
    k       "Demand zones" / zone1*zone39 /
    t       "Time periods (AM Peak, Midday, PM Peak, Overnight)" / t1*t4 /
    s       "Monte Carlo demand scenarios" / s1*s10 / ;

Alias (i, j) ;

* ==============================================================================
* 2. PARAMETERS & EXCEL IMPORT (GDXXRW)
* ==============================================================================
Parameters
    P_max(i)            "Maximum parking spot capacity at site i"
    C_max(i)            "Maximum charger capacity at site i"
    f_setup(i)          "Fixed installation cost to open hub at site i ($)"
    D_dwell(k)          "Dwelling units in zone k"
    J_jobs(k)           "Jobs in zone k"
    Covers(i,k)         "1 if zone k is within 0.125-mile buffer of site i, 0 otherwise"
    RelocCost(i,j)      "Cost to relocate one bike from site i to site j ($/bike)"
    OriginDemand(i,t,s) "Trip departures from site i at time t, scenario s"
    DestDemand(i,t,s)   "Trip arrivals at site i at time t, scenario s" ;

* --- Create instruction file for GDXXRW and convert Excel to GDX ---
$onecho > import_tasks.txt
par=P_max        rng=Sites!A2:B40       rdim=1
par=C_max        rng=Sites!A2:C40       rdim=1 cdim=0 ignoreColumns=B
par=f_setup      rng=Sites!A2:D40       rdim=1 cdim=0 ignoreColumns=B,C

par=D_dwell      rng=Zones!A2:B101      rdim=1
par=J_jobs       rng=Zones!A2:C101      rdim=1 cdim=0 ignoreColumns=B

par=Covers       rng=Coverage!A1:CW40   rdim=1 cdim=1
par=RelocCost    rng=RelocCost!A1:AN40  rdim=1 cdim=1

par=OriginDemand rng=Demand!A2:D1561    rdim=3
par=DestDemand   rng=Demand!A2:E1561    rdim=3 cdim=0 ignoreColumns=D
$offecho

$call gdxxrw.exe LoganData.xlsx @import_tasks.txt
$ifE errorLevel<>0 $abort "Error importing LoganData.xlsx! Check file name, sheet names, and ranges."

$gdxin LoganData.gdx
$load P_max C_max f_setup D_dwell J_jobs Covers RelocCost OriginDemand DestDemand
$gdxin

* --- System-Wide Scalars ---
Scalars
    c_park      "Capital cost per parking spot ($)" / 300 /
    c_charge    "Capital cost per charger ($)" / 1200 /
    c_unmet     "Penalty cost per unmet departure ($)" / 50 /
    B_max       "Maximum total capital budget for entire system ($)" / 250000 /
    P_sys_max   "Maximum total parking spots allowed across entire system" / 350 /
    C_sys_max   "Maximum total chargers allowed across entire system" / 150 /
    F_max       "Maximum total e-bike fleet size" / 300 /
    K_max       "Maximum truck capacity per rebalancing period" / 40 /
    MinHubs     "Minimum number of hubs required for city-wide equity" / 8 /
    MaxHubs     "Maximum number of hubs allowed" / 25 /
    w_dwell     "Objective weight for dwelling unit access" / 1.0 /
    w_jobs      "Objective weight for job access" / 1.0 /
    w_cost      "Objective weight for total cost" / 0.01 / ;

* ==============================================================================
* 3. DECISION VARIABLES
* ==============================================================================
Variables
    Z           "Weighted multi-objective value"
    Z_dwell     "Total unique dwelling units served"
    Z_jobs      "Total unique jobs served"
    Z_cost      "Total capital + expected operational/relocation cost ($)" ;

Binary Variables
    y(i)        "1 if micromobility hub i is selected, 0 otherwise"
    z_cov(k)    "1 if zone k is covered by at least one open hub, 0 otherwise" ;

Integer Variables
    P(i)        "Number of parking spots installed at hub i"
    C(i)        "Number of chargers installed at hub i"
    x(i,t,s)    "Number of e-bikes parked at hub i at start of period t, scenario s"
    r(i,j,t,s)  "Number of e-bikes relocated from hub i to hub j during period t, scenario s"
    u(i,t,s)    "Unmet trip origin demand (shortage) at hub i, period t, scenario s" ;

* ==============================================================================
* 4. EQUATIONS
* ==============================================================================
Equations
    Obj_Combined            "Weighted objective function"
    Calc_Dwell              "Objective 1: Maximize unique dwelling unit access"
    Calc_Jobs               "Objective 2: Maximize unique job access"
    Calc_Cost               "Objective 3: Minimize capital, relocation, and penalty costs"
    
    Zone_Coverage(k)        "Zone k is covered only if at least one covering hub is open"
    Hub_Count_Min           "Minimum number of hubs to ensure spatial equity"
    Hub_Count_Max           "Maximum number of hubs allowed"
    Cap_Parking(i)          "Parking spots cannot exceed max capacity if site is open"
    Min_Parking(i)          "Open hubs must have at least 4 parking spots"
    System_Parking_Limit    "Total parking spots across all hubs cannot exceed system limit"
    Cap_Charger(i)          "Chargers cannot exceed max charger capacity if site is open"
    Charger_Limit(i)        "Chargers cannot exceed installed parking spots"
    System_Charger_Limit    "Total chargers across all hubs cannot exceed system limit"
    Budget_Limit            "Total capital expenditure across system within budget"
    
    Fleet_Limit(t,s)        "Total active bikes cannot exceed fleet size"
    Hub_Capacity(i,t,s)     "Bikes at hub cannot exceed installed parking spots"
    Unmet_Cap(i,t,s)        "Unmet demand cannot exceed actual origin demand"
    Reloc_From_Open(i,t,s)  "Can only relocate bikes out of an open hub (up to available stock)"
    Reloc_To_Open(j,t,s)    "Can only relocate bikes into an open hub"
    No_Self_Reloc(i,t,s)    "Cannot relocate bikes from a hub to itself"
    Truck_Cap(t,s)          "Total bikes relocated cannot exceed truck capacity"
    
    Flow_Balance(i,t,s)     "Inventory conservation between consecutive periods"
    Cyclic_Balance(i,t,s)   "End-of-day wrap-around back to morning period t1" ;

* --- Objectives ---
Obj_Combined..  Z =e= w_dwell * Z_dwell + w_jobs * Z_jobs - w_cost * Z_cost ;

Calc_Dwell..    Z_dwell =e= sum(k, D_dwell(k) * z_cov(k)) ;
Calc_Jobs..     Z_jobs  =e= sum(k, J_jobs(k) * z_cov(k)) ;
Calc_Cost..     Z_cost  =e= sum(i, f_setup(i)*y(i) + c_park*P(i) + c_charge*C(i))
                          + (1 / card(s)) * sum((s,t), 
                                sum((i,j), RelocCost(i,j) * r(i,j,t,s)) 
                              + sum(i, c_unmet * u(i,t,s)) ) ;

* --- Spatial & Infrastructure Constraints ---
Zone_Coverage(k)..      z_cov(k) =l= sum(i$(Covers(i,k) = 1), y(i)) ;
Hub_Count_Min..         sum(i, y(i)) =g= MinHubs ;
Hub_Count_Max..         sum(i, y(i)) =l= MaxHubs ;

Cap_Parking(i)..        P(i) =l= P_max(i) * y(i) ;
Min_Parking(i)..        P(i) =g= 4 * y(i) ;
System_Parking_Limit..  sum(i, P(i)) =l= P_sys_max ;

Cap_Charger(i)..        C(i) =l= C_max(i) * y(i) ;
Charger_Limit(i)..      C(i) =l= P(i) ;
System_Charger_Limit..  sum(i, C(i)) =l= C_sys_max ;

Budget_Limit..          sum(i, f_setup(i)*y(i) + c_park*P(i) + c_charge*C(i)) =l= B_max ;

* --- Fleet, Demand & Rebalancing Constraints ---
Fleet_Limit(t,s)..          sum(i, x(i,t,s)) =l= F_max ;
Hub_Capacity(i,t,s)..       x(i,t,s) =l= P(i) ;

Unmet_Cap(i,t,s)..          u(i,t,s) =l= OriginDemand(i,t,s) ;

Reloc_From_Open(i,t,s)..    sum(j, r(i,j,t,s)) =l= x(i,t,s) ;
Reloc_To_Open(j,t,s)..      sum(i, r(i,j,t,s)) =l= P_max(j) * y(j) ;
No_Self_Reloc(i,t,s)..      r(i,i,t,s) =e= 0 ;
Truck_Cap(t,s)..            sum((i,j), r(i,j,t,s)) =l= K_max ;

* --- Flow Conservation & Cyclic Daily Wrap-Around ---
Flow_Balance(i,t,s)$(ord(t) < card(t))..
    x(i,t+1,s) =e= x(i,t,s) 
                 + DestDemand(i,t,s)
                 - (OriginDemand(i,t,s) - u(i,t,s))
                 + sum(j, r(j,i,t,s)) 
                 - sum(j, r(i,j,t,s)) ;

Cyclic_Balance(i,t,s)$(ord(t) = card(t))..
    x(i,'t1',s) =e= x(i,t,s) 
                  + DestDemand(i,t,s)
                  - (OriginDemand(i,t,s) - u(i,t,s))
                  + sum(j, r(j,i,t,s)) 
                  - sum(j, r(i,j,t,s)) ;

* ==============================================================================
* 5. SOLVE & EXPORT RESULTS TO EXCEL
* ==============================================================================
Model LoganMicromobility / all / ;
LoganMicromobility.optcr = 0.01 ;

Solve LoganMicromobility using MIP maximizing Z ;

Display y.l, P.l, C.l, Z_dwell.l, Z_jobs.l, Z_cost.l ;

* --- Export optimal station decisions back to Excel ---
execute_unload "LoganResults.gdx" y.l, P.l, C.l, Z_dwell.l, Z_jobs.l, Z_cost.l ;
execute 'gdxxrw.exe LoganResults.gdx var=y.l rng=Results!A2 var=P.l rng=Results!C2 var=C.l rng=Results!E2' ;