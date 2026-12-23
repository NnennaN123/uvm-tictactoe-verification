

## C1: 
## C2: 


## C3: one move through a UVM testbench

- What: Building the UVM structure around the engine so that one move travels the full path: sequence, sequencer, driver, pins, engine, monitor. No verificaiton yet we're just prinitng what we see

- Why: UVM splits a testbench into parts with one job each. Because the monitor watches independently, it can be reused to check any source of stimulus, including real traffic in a bigger chip.


## C4: Reference model and scoreboard
- What: We want the testbench to fail. A model that never fails never truly "passes" anything becasue it lacks credibility. So we're adding a scoreboard tht checks every result the monitor reports against a reference model fo the game
-Why: Because C3 cannot catch anything a wrong move still claims that there is No error, which is incorrect.