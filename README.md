# Optimal Placement of Shared Mobility E-Bike Stations in Logan, UT
# Quddoos and Torgersen-Gonzalez, 2026

Optimizing transit hub locations using GAMS and analyzing 400-meter service coverage.

## Repository Structure

### Reports & Presentations
* **`Final Report.docx`**: Comprehensive project documentation, methodology, analysis, and final conclusions.
* **`3 Min Presentation.pptx`**: Executive summary slide deck outlining key findings and visual highlights from in-progress project.

### GAMS Optimization Model & Logs
* **`Project.gms`**: Main GAMS source code containing the mathematical optimization model.
* **`Project.lst`**: GAMS listing file detailing compilation, equation/variable listings, and solver status.
* **`Project.log`**: Execution log generated during the model run.
* **`Project.lxi`**: GAMS listing index file for navigating the `.lst` output.

### Input & Output Data
* **`HubData.xlsx`**: Input dataset containing hub parameters, demand, and constraints.
* **`HubData.gdx`**: GAMS Data Exchange (GDX) file converted from `HubData.xlsx` for model ingestion.
* **`Results.gdx`**: Raw optimization output exported directly from GAMS.
* **`Results.xlsx`**: Formatted model results exported for post-processing and analysis.
* **`hubswithstops.csv`**: Tabular dataset mapping selected hubs to their corresponding transit stops.

### GIS & Spatial Visualizations
* **`shp/`**: Directory containing raw Esri shapefiles used for spatial mapping and network analysis.
* **`Hubs.kmz`**: Compressed keyhole markup file for viewing hub locations in Google Earth or GIS software.
* **`mapimage.jpg`**: Base map visualization of the study area and candidate hub locations.
* **`map400mcoverageimage.png`**: Spatial coverage map illustrating the 400-meter service buffer around the selected hubs.


---

## Prerequisites & Software
To run or inspect all files in this directory, you will need:
* **GAMS** (General Algebraic Modeling System) — to execute `Project.gms` and inspect `.gdx` files.
* **Microsoft Office / Excel** — to view reports, presentations, and `.xlsx`/`.csv` spreadsheets.
* **GIS Software** (e.g., QGIS, ArcGIS, or Google Earth) — to view `Hubs.kmz` and the files inside `shp/`.

## How to Run the Model
1. Ensure **`HubData.xlsx`** is located in the root directory.
2. Open **`Project.gms`** in GAMS Studio (or run via command line: `gams Project.gms`).
3. The script will convert input data into **`HubData.gdx`**, solve the optimization problem, and export the solution to **`Results.gdx`** and **`Results.xlsx`**.
