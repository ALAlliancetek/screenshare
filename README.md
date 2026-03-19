# Flutter WebRTC Screenshare & Remote Control (POC)

A powerful, open-source Proof of Concept (POC) application built with **Flutter**, **WebRTC**, and a custom **Node.js Signaling Server**. This application empowers users to share their Android device screen in real-time and effortlessly grant remote-control access to another device, functioning much like specialized commercial remote-desktop software (e.g., AnyDesk or TeamViewer).

## ✨ Features

- **High-Performance Screen Sharing**: Smoothly captures and broadcasts the host's entire physical screen using WebRTC.
- **Full Touch Remote Control**: Injects precise remote taps and complex swipe gestures into the Host's screen.
- **Global Android Actions**: Execute system-level hardware commands natively (Home, Back, Recents, and open Notification Drawer) from the Viewer's dashboard.
- **Cross-Network Compatibility**: Seamlessly connects across differing networks (Wi-Fi, 4G/5G) via a Node.js Socket.IO signaling tunnel hosted on Render.com. 
- **Aspect-Ratio Perfection**: The Viewer app perfectly maps native screen coordinate boundaries 1:1, guaranteeing flawlessly accurate touch-targeting, even on 3rd-party target Android framework modules.

## 🛠️ Architecture Overview

The platform uses three main technological pillars:
1. **Flutter WebRTC**: Handles generating the MediaProjection token, collecting native pixels, creating P2P ICE Candidates via Google STUN servers, and streaming the visual packets.
2. **Native Kotlin Accessibility Service**: Bypasses traditional Android OS touch restrictions. Because Android security strictly sandboxes cross-app touch interaction, this app implements a custom background `AccessibilityService`. The service receives normalized coordinates over the WebRTC data channel and executes `dispatchGesture()` natively on the Host OS.
3. **Socket.IO Signaling Server**: A lightweight Node.js handshake mediator that connects the Host and the Viewer via a randomly generated 9-digit code without needing static IP addresses. 

## 🚀 Installation & Setup

### Requirements
- **Host Device**: Must be a physical Android device (Android 10+). Due to deep Apple security sandboxing limitations, iOS devices strictly *cannot* act as the Host or be remotely controlled.
- **Viewer Device**: Can be an Android device, an iOS device, or an Emulator. 

### Step 1: Install the Application
Deploy the pre-signed generated Release APK (`build/app/outputs/flutter-apk/app-release.apk`) directly onto both your **Host** and **Viewer** Android devices.

### Step 2: Grant Screen-Sharing Security Privileges (Host Only)
Before an Android device can be controlled, the app heavily relies on Android's Accessibility suite for raw touch injection:
1. Open the Android **Settings** app.
2. Navigate to **Accessibility** -> **Installed Apps / Downloaded Apps**.
3. Find **screenshare** and toggle the switch to **ON**.
*(If a prompt appears warning about full device control, tap **Allow**).*

## 📱 How to Use The App

### As the Host (Sharing Your Screen):
1. Open the App. You will immediately see your incredibly unique **9-Digit ID Code** (e.g., `123456789`).
2. Share this 9-Digit code with your Viewer partner.
3. Tap **"Share Screen"**. 
4. The system will prompt you with a standard security warning asking if you want to allow the app to cast / record your screen. **Tap "Start Now"**.
5. Your screen is now officially live! Do not close the app fully; you can optionally minimize it and go about your tasks.

### As the Viewer (Controlling the Screen):
1. Open the App. 
2. In the text field, explicitly enter the **9-Digit ID Code** that the Host provided you.
3. Tap the blue **"Wait Screen"** (View) button.
4. If the server connection (Socket.IO) succeeds, you will immediately see a live feed of the Host's screen perfectly rendered. 

#### Controls Available to the Viewer:
- **Tap**: Quickly press anywhere on the video feed to simulate a finger tap inside whichever app the Host has focused. 
- **Swipe**: Drag your finger rapidly across the video feed to physically scroll through the Host's homescreen, browsers, or list views.
- **Action Dashboard**: The `BottomNavigationBar` contains buttons for:
  - 🔙 **Back**: Navigates backwards.
  - 🏠 **Home**: Drops the Host directly to their desktop launcher.
  - 🗂️ **Recents**: Opens the Host's multi-tasking tray.
  - 🔔 **Notify**: Automatically slides down the Host's top notifications drop-down panel. 

## ☁️ Modifying the Signaling Server
The app's WebRTC handshake tunnel currently relies on a Node.js socket server active on Render:
- **Server Health / Logs**: [Render Dashboard](https://dashboard.render.com/)
- **API URL**: `https://screenshare-api-734r.onrender.com`

*Note: Render's free tier spins down idle instances to conserve energy. The very first connection after 15 minutes of inactivity may take ~60 seconds to "wake up" the server. The Flutter app has an expanded connection timeout to gracefully accommodate this heavy latency!*
