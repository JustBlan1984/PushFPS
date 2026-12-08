# Veyra 2.2.5 NVIDIA capture update

Close Veyra, extract the entire ZIP, and run `Install.cmd`. Launch Veyra with your existing shortcut. The installer verifies the stock file hashes and saves a rollback copy before replacing files. To restore, close Veyra and run `Revert-to-stock.cmd`. Another copy of the revert command and its helper is stored in `.capture-tuning-225` inside your Veyra installation. Run the revert command before applying a future official update.

With compatible 60→30 capture, 2× NVIDIA VFG and FG Smooth enabled, the smoothing reserve gradually decreases after 60 consecutive regular content pairs. Scene changes and irregular cadence restore the normal reserve. FG Smooth off uses stock pacing. Stall diagnostics keep the first detailed event and count additional stalls with the worst observed time. FFmpeg uses the 9.0.3 maintenance release with Veyra’s patch checks. Your preferences stay in your current profile.

The engine uses the [Veyra 2.2.5 source revision](https://github.com/Likely7/Veyra-NRVideo/tree/4be50a12a51dbb874a9f973ce7451ea610d8d710). The [build instructions and patches](https://github.com/JustBlan1984/PushFPS/tree/veyra/2.2.5-capture-tuning/capture) use the [FFmpeg source revision](https://github.com/FFmpeg/FFmpeg/tree/76c070aa057b590b75343e848f8b98b03c496572). See the included third-party license notices.
