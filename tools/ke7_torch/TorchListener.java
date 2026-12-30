package org.ke7.torch;

import android.hardware.camera2.CameraManager;

public class TorchListener extends CameraManager.TorchCallback {
    private final TorchActivity activity;
    public TorchListener(TorchActivity activity) { this.activity = activity; }
    @Override public void onTorchModeUnavailable(String cameraId) {
        activity.onTorchAvail(cameraId);
    }
    @Override public void onTorchModeChanged(String cameraId, boolean enabled) {
        activity.onTorchChanged(cameraId, enabled);
    }
}
