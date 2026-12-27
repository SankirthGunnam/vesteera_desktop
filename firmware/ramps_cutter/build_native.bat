@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul
if not exist .pio\build\native mkdir .pio\build\native
cl /nologo /EHsc /std:c++17 /DNATIVE_SIM /I include /Fo:.pio\build\native\ /Fe:.pio\build\native\program.exe src\gcode.cpp src\io_native.cpp src\planner.cpp src\protocol.cpp src\settings.cpp src\sim_main.cpp src\stepper_native.cpp
