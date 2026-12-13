# OpenRoute

Rutgers ECE Senior Capstone, FA26-02

Olisadebe Ojukwu, Ger Celestin, Carlos Ortiz, Pierrelynn Theodore

Advisor: Jorge Ortiz

OpenRoute uses a LilyGO T-Display-S3 AMOLED board and a Flutter Android app. The board handles the ride timer and BLE controls. The phone records location data, stores rides and provides campus route planning using BRouter and OpenStreetMap.

## Files

- `firmware/`: Arduino sketch and setup notes
- `mobile_app/`: Flutter Android source
- `data/`: raw ride CSV, processed data and summary
- `analyze_ride.py`: analysis and plotting script
- `figures/`: report plots
- `documentation/`: report review draft

## Ride test

Busch to College Avenue, December 12, 2026: 574 samples, 1.532 mi, 658.897 s, average speed 8.37 mph, maximum sampled speed 18.63 mph. Mean reported horizontal accuracy was 6.64 m. All recorded samples indicated an active BLE connection. These are phone-based measurements, not independently verified position error or BLE packet delivery. Standalone GNSS, microSD logging and battery endurance were not validated. Archived simulated rides in the app are not used for the results.

## Reproduce results

```sh
python -m pip install -r requirements.txt
python analyze_ride.py
```

The original app export is `data/busch_college-ave_12-12.csv`. `data/busch_to_college_raw.csv` is an identical copy used by the analysis script.

Map data: © OpenStreetMap contributors (https://www.openstreetmap.org/copyright). Routing: BRouter (https://brouter.de/brouter/index.html).

The ride CSV contains timestamped coordinates. Obtain team and rider approval before public release.
