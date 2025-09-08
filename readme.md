# Taxi Meter SystemVerilog Implementation

This project implements a taxi meter system using SystemVerilog. The system calculates fare based on distance traveled and time elapsed, with different modes depending on vehicle speed.

## Project Structure

- `src/`: Source code directory containing all SystemVerilog modules
  - `taxi_meter_top.sv`: Top-level module integrating all components
  - `speed_detector.sv`: Detects vehicle speed mode (distance vs time counting)
  - `distance_counter.sv`: Counts distance traveled in distance mode
  - `time_counter.sv`: Counts time elapsed in time mode
  - `fare_calc.sv`: Calculates fare based on distance and time
  - `control_fsm.sv`: Finite state machine controlling system operation
  - `display_driver.sv`: Drives display output
  - `utils/`: Utility modules
    - `clk_divider.sv`: Clock divider utility
    - `key_debounce.sv`: Key debouncing utility

- `sim/`: Simulation testbenches for each module

## Modules Description

### speed_detector
- **Purpose**: Determines if vehicle is in distance counting mode (>2m/s) or time counting mode (≤2m/s)
- **Inputs**: 1Hz clock, wheel pulse signal (each pulse = 2m)
- **Outputs**: Mode signal (1=distance mode, 0=time mode)
- **Simulation**: `sim/speed_detector_tb.sv`

### distance_counter
- **Purpose**: Counts distance traveled when in distance mode
- **Inputs**: Clock, reset, enable (from speed_detector), wheel pulses
- **Outputs**: Distance count
- **Simulation**: `sim/distance_counter_tb.sv`

### time_counter
- **Purpose**: Counts time elapsed when in time mode
- **Inputs**: Clock, reset, enable (from speed_detector)
- **Outputs**: Time count
- **Simulation**: `sim/time_counter_tb.sv`

### fare_calc
- **Purpose**: Calculates total fare based on distance and time
- **Inputs**: Distance count, time count, base fare rates
- **Outputs**: Total fare
- **Simulation**: `sim/fare_calc_tb.sv`

### control_fsm
- **Purpose**: Controls overall system state (idle, running, stopped)
- **Inputs**: Start/stop signals, mode from speed_detector
- **Outputs**: Enable signals for counters
- **Simulation**: `sim/control_fsm_tb.sv`

### display_driver
- **Purpose**: Formats and outputs fare/distance/time for display
- **Inputs**: Fare, distance, time values
- **Outputs**: Display data
- **Simulation**: `sim/display_driver_tb.sv`

### taxi_meter_top
- **Purpose**: Top-level integration of all modules
- **Inputs**: System clock, wheel pulses, control signals
- **Outputs**: Display data, fare output
- **Simulation**: `sim/taxi_meter_top_tb.sv`

## Simulation

Each module includes a dedicated testbench in the `sim/` directory. To run simulations:

1. Use your preferred SystemVerilog simulator (e.g., ModelSim, VCS, Vivado)
2. Compile the module and its testbench
3. Run the simulation
4. Check waveforms and outputs for correct behavior

Example simulation command (using ModelSim):
```
vsim -c sim.speed_detector_tb -do "run -all; quit"
```

## Usage

1. Instantiate the `taxi_meter_top` module in your design
2. Connect wheel pulse input (each pulse represents 2m of travel)
3. Provide 1Hz clock for timing
4. System automatically switches between distance and time counting modes
5. Read fare output from the module

## Requirements

- SystemVerilog compatible simulator
- 1Hz clock input for timing
- Wheel pulse input for distance measurement

## Notes

- Each wheel pulse corresponds to 2 meters of real-world distance
- Speed > 2m/s triggers distance counting mode
- Speed ≤ 2m/s triggers time counting mode
- Fare calculation combines distance-based and time-based charges