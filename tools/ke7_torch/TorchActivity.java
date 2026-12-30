package org.ke7.torch;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.hardware.camera2.CameraAccessException;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

public class TorchActivity extends Activity implements View.OnClickListener {
    private CameraManager cm;
    private String backId = null;
    private String frontId = null;
    private boolean backOn = false;
    private boolean frontOn = false;
    private Button btnBack, btnFront, btnBoth, btnOff;
    private TextView status;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(new String[] { Manifest.permission.CAMERA }, 1);
        }
        cm = (CameraManager) getSystemService(Context.CAMERA_SERVICE);
        findCameras();

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(48, 96, 48, 48);

        TextView title = new TextView(this);
        title.setText("KE7 Flashlight Control");
        title.setTextSize(24.0f);
        root.addView(title);

        status = new TextView(this);
        status.setTextSize(16.0f);
        root.addView(status);

        btnBack = new Button(this);
        btnBack.setOnClickListener(this);
        root.addView(btnBack);

        btnFront = new Button(this);
        btnFront.setOnClickListener(this);
        root.addView(btnFront);

        btnBoth = new Button(this);
        btnBoth.setText("Turn BOTH ON");
        btnBoth.setOnClickListener(this);
        root.addView(btnBoth);

        btnOff = new Button(this);
        btnOff.setText("Turn ALL OFF");
        btnOff.setOnClickListener(this);
        root.addView(btnOff);

        setContentView(root);
        cm.registerTorchCallback(new TorchListener(this), new Handler(Looper.getMainLooper()));
        updateUi();
    }

    public void onTorchAvail(String id) {
        if (id.equals(backId)) backOn = false;
        if (id.equals(frontId)) frontOn = false;
        updateUi();
    }

    public void onTorchChanged(String id, boolean enabled) {
        if (id.equals(backId)) backOn = enabled;
        if (id.equals(frontId)) frontOn = enabled;
        updateUi();
    }

    private void findCameras() {
        try {
            String[] ids = cm.getCameraIdList();
            for (int i = 0; i < ids.length; i++) {
                String id = ids[i];
                CameraCharacteristics c = cm.getCameraCharacteristics(id);
                Integer facing = c.get(CameraCharacteristics.LENS_FACING);
                Boolean flash = c.get(CameraCharacteristics.FLASH_INFO_AVAILABLE);
                if (flash != null && !flash.booleanValue()) continue;
                if (facing != null && facing.intValue() == CameraCharacteristics.LENS_FACING_BACK) backId = id;
                if (facing != null && facing.intValue() == CameraCharacteristics.LENS_FACING_FRONT) frontId = id;
            }
        } catch (Exception e) {}
        if (backId == null) backId = "0";
        if (frontId == null) frontId = "1";
    }

    private void setBack(boolean on) {
        if (backId == null) return;
        try {
            cm.setTorchMode(backId, on);
            backOn = on;
        } catch (Exception e) { status.setText("Back error: " + e); }
        updateUi();
    }

    private void setFront(boolean on) {
        if (frontId == null) return;
        try {
            cm.setTorchMode(frontId, on);
            frontOn = on;
        } catch (Exception e) { status.setText("Front error: " + e); }
        updateUi();
    }

    private void updateUi() {
        if (btnBack == null) return;
        btnBack.setText("Rear flash (" + backId + "): " + (backOn ? "ON" : "OFF"));
        btnFront.setText("Front flash (" + frontId + "): " + (frontOn ? "ON" : "OFF"));
        status.setText("Rear: " + (backOn ? "ON" : "OFF") + "    Front: " + (frontOn ? "ON" : "OFF"));
    }

    @Override public void onClick(View v) {
        if (v == btnBack) setBack(!backOn);
        else if (v == btnFront) setFront(!frontOn);
        else if (v == btnBoth) { setBack(true); setFront(true); }
        else if (v == btnOff) { setBack(false); setFront(false); }
    }

    @Override protected void onDestroy() {
        setBack(false);
        setFront(false);
        super.onDestroy();
    }
}
