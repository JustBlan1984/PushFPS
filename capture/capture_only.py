"""Create a PS5 HDMI capture-only variant of the pinned Veyra source tree."""
from pathlib import Path
import shutil
import subprocess

assets = Path(__file__).resolve().parent
subprocess.run(["git", "apply", "--ignore-space-change", str(assets / "capture-timing.patch")], check=True)
def replace(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f"Unexpected Veyra source around {old[:72]!r}")
    return text.replace(old, new)

def section(text, first, last, replacement=""):
    start=text.index(first)
    end=text.index(last,start+len(first))
    return text[:start]+replacement+text[end:]

def write(path,data):
    Path(path).write_text(data,encoding="utf-8",newline="\n")

cm=Path("CMakeLists.txt").read_text(encoding="utf-8")
for name in ("NvencD3D12Encoder.cpp","NvencLiveEncoder.cpp","MfVideoEncoder.cpp","VideoEncoderFactory.cpp"):
    cm=replace(cm,"    src/sink/"+name+"\n","")
cm=replace(cm," src/engine/VideoExportJob.cpp "," src/engine/CaptureOutputs.cpp ")
cm=replace(cm," src/engine/LiveRecorder.cpp "," ")
cm=replace(cm," src/engine/ReplayBuffer.cpp)\n",")\n")
cm=replace(cm,"  target_sources(veyra_engine PRIVATE src/engine/VirtualCamera.cpp src/virtualcam/CameraRegistration.cpp)\n","")
cm=replace(cm,"target_link_libraries(veyra_engine PUBLIC veyra_virtualcam_transport advapi32)","target_link_libraries(veyra_engine PUBLIC advapi32)")
cm=replace(cm,"  add_dependencies(veyra_qml_ui veyra_virtualcam_components)","  qt_add_resources(veyra_qml_ui \"ps5_capture\" PREFIX \"/ps5\" FILES Ps5Capture.qml)")
write("CMakeLists.txt",cm)
shutil.copyfile(assets/"CaptureOutputs.cpp","src/engine/CaptureOutputs.cpp")
shutil.copyfile(assets/"Ps5Capture.qml","Ps5Capture.qml")

entry=Path("apps/veyra-qml/main.cpp")
main=entry.read_text(encoding="utf-8")
main=section(main,"    // ExportJobManager relaunches","    // Use exactly the same profile",
    '    if (argc > 1 && std::strcmp(argv[1], "--export-worker") == 0) return 2;\n\n')
main=section(main,"    const QString ipcPipeName =", "    const bool quietStartupFailure")
main=section(main,"    // Custom (Chrome bridge): local HTTP", "    // Qt reports QML failures")
main=replace(main,'engine.loadFromModule("Veyra", "Main");','''if (qEnvironmentVariableIntValue("VEYRA_CAPTURE_FULL_MENUS") == 1) {
        engine.loadFromModule("Veyra", "Main");
    } else {
        engine.load(QUrl(QStringLiteral("qrc:/ps5/Ps5Capture.qml")));
    }''')
main=section(main,"    QTimer startupOpen;", "    const int rc = app.exec();",'''    profileInstance.listen(reinterpret_cast<HWND>(window->winId()), [window](const QString&) {
        window->raise();
        window->requestActivate();
    });
''')
main=replace(main,"    ipcServer.close();\n","")
write(entry,main)

engine=Path("src/engine/EngineController.cpp")
source=engine.read_text(encoding="utf-8")
opening="void EngineController::open(HWND video,const std::wstring& path,PlayerOptions opts){"
source=replace(source, opening, opening+'\n    if (!path.starts_with(L"capture:") && !path.starts_with(L"capture2:")) return;')
write(engine,source)
