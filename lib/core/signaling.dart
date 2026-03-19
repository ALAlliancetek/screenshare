import 'dart:convert';
import 'dart:io';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:flutter_background/flutter_background.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';

typedef OnStreamStateCallback = void Function(MediaStream stream);

class Signaling {
  final String localCode;
  
  // Replace with your computer's IP address if running on device
  // e.g. 'http://192.168.1.100:3000'
  static Future<String> getServerUrl() async {
    /*if (Platform.isAndroid) {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      final isEmulator = !androidInfo.isPhysicalDevice;
      if (isEmulator) {
        return 'http://10.0.2.2:3000';
      } else {
        return 'http://192.168.1.3:3000'; // Replace with your real device host IP
      }
    }
    // For iOS simulator, use 127.0.0.1 or your host IP
    return 'http://127.0.0.1:3000';*/
    return 'https://screenshare-api-734r.onrender.com';
  }
  //Use https://dashboard.render.com/web/srv-d6tpm994tr6s73bqvvu0/logs?r=1h for Server Code API hosted on Render.com

  String serverUrl = 'http://192.168.1.3:3000'; // Default, will be updated

  IO.Socket? socket;
  RTCPeerConnection? peerConnection;
  MediaStream? localStream;
  MediaStream? remoteStream;

  OnStreamStateCallback? onAddRemoteStream;
  Function(String)? onError;
  Function()? onConnectedToPeer;

  static const MethodChannel _channel = MethodChannel('media_projection_service');

  Signaling(this.localCode);

  void init() async {
    serverUrl = await getServerUrl();
    socket = IO.io(serverUrl, <String, dynamic>{
      'transports': ['websocket', 'polling'], // Allow polling fallback for cloud hosts like Render
      'autoConnect': false,
      'forceNew': true,
      'timeout': 60000, // Wait 60s because Render's free tier takes ~50s to wake up!
    });

    socket!.connect();

    socket!.onConnect((_) {
      print('✅ Connected to Socket.IO Signaling Server');
      socket!.emit('register', {'code': localCode});
    });

    socket!.onConnectError((data) {
      print('❌ Socket.IO Connect Error: $data');
      if (onError != null) onError!('Connection error: $data');
    });

    socket!.onDisconnect((_) {
      print('🔴 Disconnected from Signaling Server');
    });

    socket!.on('message', (data) async {
      await _handleIncomingMessage(data);
    });

    socket!.on('error_msg', (data) {
      if (onError != null) onError!(data.toString());
    });
  }

  List<RTCIceCandidate> _remoteCandidates = [];
  bool _isRemoteSet = false;
  String? remoteCode;
  Function(Map<String, dynamic>)? onRemoteControlCommand;

  Future<void> _handleIncomingMessage(Map<String, dynamic> data) async {
    final type = data['type'];
    final sender = data['sender'];
    
    // Always store the sender as our active remote code
    remoteCode = sender;
    
    // Intercept remote control commands sent via the standard message channel
    if (type == 'tap' || type == 'swipe' || type == 'action') {
      if (onRemoteControlCommand != null) {
        onRemoteControlCommand!(data);
      }
      return;
    }
    
    if (peerConnection == null) {
      await _createPeerConnection(sender);
    }

    if (type == 'offer') {
      print('Received Offer from $sender');
      await peerConnection!.setRemoteDescription(
        RTCSessionDescription(data['sdp'], data['type']),
      );
      
      final answer = await peerConnection!.createAnswer();
      await peerConnection!.setLocalDescription(answer);

      // Send the answer back
      _sendMessage(sender, {
        'type': 'answer',
        'sdp': answer.sdp,
      });

      _isRemoteSet = true;
      // Now it is perfectly safe to add queued candidates
      for (var candidate in _remoteCandidates) {
        try {
          await peerConnection!.addCandidate(candidate);
        } catch (e) {
          print('Error adding queued candidate: $e');
        }
      }
      _remoteCandidates.clear();

    } else if (type == 'answer') {
      print('Received Answer from $sender');
      await peerConnection!.setRemoteDescription(
        RTCSessionDescription(data['sdp'], data['type']),
      );
      _isRemoteSet = true;
      // Add queued candidates
      for (var candidate in _remoteCandidates) {
        try {
          await peerConnection!.addCandidate(candidate);
        } catch (e) {
          print('Error adding queued candidate: $e');
        }
      }
      _remoteCandidates.clear();
      if (onConnectedToPeer != null) onConnectedToPeer!();

    } else if (type == 'candidate') {
      print('Received ICE Candidate');
      final candidate = RTCIceCandidate(
        data['candidate'],
        data['sdpMid'],
        data['sdpMLineIndex'],
      );
      
      if (_isRemoteSet) {
        await peerConnection!.addCandidate(candidate);
      } else {
        print('Queueing Candidate until remote description is set');
        _remoteCandidates.add(candidate);
      }
    }
  }

  Future<void> _createPeerConnection(String targetCode) async {
    final configuration = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan'
    };

    peerConnection = await createPeerConnection(configuration);

    try {
      // Specifically tell the WebRTC engine that we want to RECEIVE video.
      // Without this, when it tries to create an answer for a screen-share offer,
      // the state machine can crash because the local stream is empty.
      await peerConnection!.addTransceiver(
        kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
        init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
      );
    } catch (e) {
      print('Notice: Could not add transceiver: $e');
    }

    peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
      print('Got ICE Candidate, sending to target...');
      _sendMessage(targetCode, {
        'type': 'candidate',
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };

    // When we receive a stream from the other device
    peerConnection!.onAddStream = (MediaStream stream) {
      print('Received Remote Stream');
      remoteStream = stream;
      if (onAddRemoteStream != null) {
        onAddRemoteStream!(stream);
      }
    };
    
    // Also log connection state changes
    peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
      print('Connection state changed: $state');
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
         if (onConnectedToPeer != null) onConnectedToPeer!();
      }
    };
  }

  void _sendMessage(String target, Map<String, dynamic> payload) {
    socket!.emit('message', {
      'target': target,
      'sender': localCode,
      'payload': payload,
    });
  }

  Future<void> shareScreen(String targetCode) async {
    // We intentionally trigger a manual Media Projection Service here first.
    // This allows us to start a custom Foreground Service to satisfy Android 14+ security constraints
    // before the WebRTC plugin natively crashes trying to capture the screen without one.
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('startMediaProjectionService');
      } catch (e) {
        print('Failed to start MediaProjectionService: $e');
      }
    }
    
    await _createPeerConnection(targetCode);

    final mediaConstraints = <String, dynamic>{
      'audio': false,
      'video': {
        'mandatory': {
          'minFrameRate': '15',
          'maxFrameRate': '20',
        },
        'optional': [],
      }
    };

    try {
      // Capture the screen. flutter_webrtc internally calls createScreenCaptureIntent() properly!
      // This will now unfortunately prompt the user a second time, but it guarantees no SecurityException crash!
      localStream = await navigator.mediaDevices.getDisplayMedia(mediaConstraints);

      // Start the generic foreground service strictly AFTER Android passes the token back!
      // Otherwise, Android 14 will terminate the app due to a SecurityException.
      if (Platform.isAndroid) {
        final androidConfig = FlutterBackgroundAndroidConfig(
          notificationTitle: "Screen Sharing",
          notificationText: "Live viewing enabled",
          notificationImportance: AndroidNotificationImportance.normal,
        );
        bool initialized = await FlutterBackground.initialize(androidConfig: androidConfig);
        if (initialized) {
           await FlutterBackground.enableBackgroundExecution();
        }
      }

      // Add local stream tracks to our PeerConnection
      localStream!.getTracks().forEach((track) {
        peerConnection!.addTrack(track, localStream!);
      });

      // Create Offer
      final offer = await peerConnection!.createOffer();
      await peerConnection!.setLocalDescription(offer);

      print('Sending Offer to $targetCode');
      _sendMessage(targetCode, {
        'type': 'offer',
        'sdp': offer.sdp,
      });

    } catch (e) {
      print('Error capturing screen: $e');
      if (onError != null) onError!('Failed to capture screen: $e');
    }
  }

  // User B closes resources
  void dispose() {
    localStream?.dispose();
    remoteStream?.dispose();
    peerConnection?.dispose();
    socket?.disconnect();
    socket?.dispose();
  }

  // Remote control command handler
  void sendRemoteControlCommand(Map<String, dynamic> command) {
    if (remoteCode != null) {
      _sendMessage(remoteCode!, command);
    } else {
      print('Cannot send remote control command: remoteCode is unknown.');
    }
  }

  void listenForRemoteControl(void Function(Map<String, dynamic>) handler) {
    onRemoteControlCommand = handler;
  }
}
