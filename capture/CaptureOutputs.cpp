#include "veyra/engine/EngineController.h"
#include "veyra/engine/LiveRecorder.h"
#include "veyra/engine/VirtualCamera.h"
#include "veyra/engine/VideoExportJob.h"

namespace veyra::engine {
// The shared player bridge queries these interfaces even in capture-only mode.
// No encoder, buffer, device registration or worker is constructed.
struct LiveRecorder::State {};
LiveRecorder::LiveRecorder(bool) {}
LiveRecorder::~LiveRecorder() = default;
void LiveRecorder::setOverlays(OverlayStack*) {}
bool LiveRecorder::start(const RecordingSettings&, std::wstring& error) { error = L"Capture-only build"; return false; }
void LiveRecorder::stop(const std::wstring&) {}
bool LiveRecorder::saveReplay(const std::wstring&, std::wstring& error) { error = L"Capture-only build"; return false; }
bool LiveRecorder::active() const { return false; }
RecordingStatus LiveRecorder::status() const { return {}; }
void LiveRecorder::setPresentRateHint(double) {}
void LiveRecorder::sessionEnded(const std::wstring&) {}
void LiveRecorder::waitIdle(uint32_t) {}
bool LiveRecorder::blocksPrepareAhead() const { return false; }
bool LiveRecorder::record(ID3D12GraphicsCommandList*, const Frame&) { return false; }
void LiveRecorder::submitted(ID3D12Fence*, uint64_t) {}
void LiveRecorder::discarded() {}

struct VirtualCamera::State {};
struct VirtualCamera::Worker {};
VirtualCamera::VirtualCamera(SetupLauncher) {}
VirtualCamera::~VirtualCamera() = default;
bool VirtualCamera::start(uint32_t, std::wstring& error) { error = L"Capture-only build"; return false; }
void VirtualCamera::stop() {}
bool VirtualCamera::uninstall(std::wstring& error) { error = L"Capture-only build"; return false; }
bool VirtualCamera::installForAllUsers(std::wstring& error) { error = L"Capture-only build"; return false; }
void VirtualCamera::sessionEnded() {}
void VirtualCamera::setOverlays(OverlayStack*) {}
void VirtualCamera::setIncludeOverlays(bool) {}
VirtualCameraStatus VirtualCamera::status() const { return {}; }
bool VirtualCamera::needsFrame() const { return false; }
bool VirtualCamera::blocksPrepareAhead() const { return false; }
bool VirtualCamera::record(ID3D12GraphicsCommandList*, const Frame&) { return false; }
void VirtualCamera::submitted(ID3D12Fence*, uint64_t) {}
void VirtualCamera::discarded() {}

bool exportVideo(const std::wstring&, const std::wstring&, PlayerOptions, bool,
                 std::atomic<bool>&, const std::function<void(double,const std::wstring&)>&,
                 unsigned, const std::function<bool()>&, const std::function<void(const ExportCounts&)>&,
                 ExportResume*, const ExportSegments&, unsigned) { return false; }
bool joinExportSegments(const ExportSegments&, const std::wstring&, bool, std::wstring& error) {
    error = L"Capture-only build";
    return false;
}
}

#include "veyra/sink/VideoEncoder.h"
namespace veyra::sink {
EncoderCapability queryMediaFoundationEncoder(bool) { return {}; }
std::unique_ptr<VideoEncoder> openVideoEncoder(gfx::D3D12DeviceContext&, gfx::CommandSlotRing&, pipeline::EnhanceGraph&, const EncoderConfig&, PacketWriter, std::wstring& detail) {
    detail = L"Capture-only build";
    return nullptr;
}
}
