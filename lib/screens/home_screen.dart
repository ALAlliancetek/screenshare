import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'viewer_screen.dart';
import '../core/signaling.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final String localCode = Random().nextInt(999999999).toString().padLeft(9, '0');
  late Signaling signaling;
  final TextEditingController joinController = TextEditingController();
  bool isScreenSharing = false;

  @override
  void initState() {
    super.initState();
    signaling = Signaling(localCode);
    signaling.init();
    
    signaling.onError = (message) {
      if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
         setState(() {
           isScreenSharing = false;
         });
      }
    };
    
    signaling.onConnectedToPeer = () {
       if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Connected to Peer!')));
       }
    };

    // Listen for remote control commands and call native Android for injection
    signaling.listenForRemoteControl((command) async {
      if (command['type'] == 'tap' || command['type'] == 'swipe' || command['type'] == 'action') {
        const platform = MethodChannel('remote_control_service');
        try {
          await platform.invokeMethod('injectTouchEvent', command);
        } catch (e) {
          print('Failed to inject touch event: $e');
        }
      }
    });
  }

  @override
  void dispose() {
    signaling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Screenshare POC'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your ID (Send to Viewer)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  localCode,
                  style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: localCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied ID to clipboard.')));
                  },
                )
              ],
            ),
            SizedBox(height: 60),
            Divider(thickness: 2),
            SizedBox(height: 60),
            TextField(
              controller: joinController,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Enter Partner ID',
                hintText: 'e.g. 123456789',
              ),
              keyboardType: TextInputType.number,
            ),
            SizedBox(height: 20),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: isScreenSharing ? null : () async {
                    if (joinController.text.trim().isEmpty) return;
                    
                    bool hasAccessibility = false;
                    try {
                      hasAccessibility = await const MethodChannel('remote_control_service')
                          .invokeMethod('checkAccessibilityService') ?? false;
                    } catch (e) {
                      print('Error checking accessibility: $e');
                    }
                    
                    if (!hasAccessibility) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Please enable Accessibility Service for remote control.'),
                          duration: Duration(seconds: 4),
                        ),
                      );
                      try {
                        await const MethodChannel('remote_control_service')
                            .invokeMethod('requestAccessibilityService');
                      } catch (e) {
                        print('Error requesting accessibility: $e');
                      }
                      return;
                    }

                    setState(() {
                      isScreenSharing = true;
                    });
                    await signaling.shareScreen(joinController.text.trim());
                  },
                  icon: Icon(Icons.screen_share),
                  label: Text('Share Screen'),
                  style: ElevatedButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15)),
                ),
                if (isScreenSharing)
                  Padding(
                    padding: const EdgeInsets.only(top: 15.0),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        signaling.dispose();
                        setState(() {
                          isScreenSharing = false;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Screen sharing stopped.')),
                        );
                      },
                      icon: Icon(Icons.stop_circle),
                      label: Text('Stop Sharing'),
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                SizedBox(height: 15),
                ElevatedButton.icon(
                  onPressed: () {
                     // Viewer just navigates to the Viewer Screen passing the local code's Signaling instance.
                     // The Host will send the offer here once they hit "Share Screen"
                     Navigator.of(context).push(
                       MaterialPageRoute(
                          builder: (context) => ViewerScreen(signaling: signaling)
                       )
                     );
                  },
                  icon: Icon(Icons.visibility),
                  label: Text('Wait Screen'),
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ));
  }
}
