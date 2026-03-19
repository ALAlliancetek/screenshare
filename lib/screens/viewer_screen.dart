import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../core/signaling.dart';

class ViewerScreen extends StatefulWidget {
  final Signaling signaling;

  ViewerScreen({required this.signaling});

  @override
  _ViewerScreenState createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  bool _isLoading = true;
  Offset? _swipeStart;
  Offset? _swipeEnd;
  DateTime? _swipeStartTime;
  String? _lastActionMessage;

  @override
  void initState() {
    super.initState();
    initRenderer();
  }

  void initRenderer() async {
    await _remoteRenderer.initialize();

    // Listen to signaling object logic
    widget.signaling.onAddRemoteStream = (MediaStream stream) {
      if (mounted) {
        setState(() {
          _remoteRenderer.srcObject = stream;
          _isLoading = false;
        });
      }
    };
  }

  void _showActionMessage(String message) {
    setState(() {
      _lastActionMessage = message;
    });
    Future.delayed(Duration(seconds: 2), () {
      if (mounted && _lastActionMessage == message) {
        setState(() {
          _lastActionMessage = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Viewing Remote Screen'),
        backgroundColor: Colors.black,
      ),
      backgroundColor: Colors.black,
      body: Center(
        child: _isLoading 
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Waiting for host to share screen...', style: TextStyle(color: Colors.white)),
                ],
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  double videoWidth = _remoteRenderer.videoWidth.toDouble();
                  double videoHeight = _remoteRenderer.videoHeight.toDouble();
                  if (videoWidth == 0 || videoHeight == 0) return Container();
                  
                  return Center(
                    child: AspectRatio(
                      aspectRatio: videoWidth / videoHeight,
                      child: GestureDetector(
                        onTapUp: (details) {
                          final RenderBox box = context.findRenderObject() as RenderBox;
                          final localPosition = box.globalToLocal(details.globalPosition);
                          
                          double xPct = localPosition.dx / box.size.width;
                          double yPct = localPosition.dy / box.size.height;
                          
                          widget.signaling.sendRemoteControlCommand({
                            'type': 'tap',
                            'xPct': xPct.clamp(0.0, 1.0),
                            'yPct': yPct.clamp(0.0, 1.0),
                          });
                          _showActionMessage('Tap sent.');
                        },
                        onPanStart: (details) {
                          final RenderBox box = context.findRenderObject() as RenderBox;
                          _swipeStart = box.globalToLocal(details.globalPosition);
                          _swipeStartTime = DateTime.now();
                        },
                        onPanUpdate: (details) {
                          final RenderBox box = context.findRenderObject() as RenderBox;
                          _swipeEnd = box.globalToLocal(details.globalPosition);
                        },
                        onPanEnd: (details) {
                          if (_swipeStart != null && _swipeEnd != null && _swipeStartTime != null) {
                            final RenderBox box = context.findRenderObject() as RenderBox;
                            double startXPct = _swipeStart!.dx / box.size.width;
                            double startYPct = _swipeStart!.dy / box.size.height;
                            double endXPct = _swipeEnd!.dx / box.size.width;
                            double endYPct = _swipeEnd!.dy / box.size.height;

                            int durationMs = DateTime.now().difference(_swipeStartTime!).inMilliseconds;
                            if (durationMs < 50) durationMs = 50;
                            if (durationMs > 1500) durationMs = 1500;

                            widget.signaling.sendRemoteControlCommand({
                              'type': 'swipe',
                              'startXPct': startXPct.clamp(0.0, 1.0),
                              'startYPct': startYPct.clamp(0.0, 1.0),
                              'endXPct': endXPct.clamp(0.0, 1.0),
                              'endYPct': endYPct.clamp(0.0, 1.0),
                              'durationMs': durationMs,
                            });
                            _showActionMessage('Swipe sent ($durationMs ms).');
                          }
                          _swipeStart = null;
                          _swipeEnd = null;
                          _swipeStartTime = null;
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RTCVideoView(
                              _remoteRenderer,
                              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                            ),
                            if (_lastActionMessage != null)
                              Positioned(
                                bottom: 30,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: Colors.black87,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _lastActionMessage!,
                                      style: TextStyle(color: Colors.white, fontSize: 16),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.grey[900],
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white70,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        type: BottomNavigationBarType.fixed,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.arrow_back),
            label: 'Back',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu),
            label: 'Recents',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications),
            label: 'Notify',
          ),
        ],
        onTap: (index) {
          String action = 'home';
          if (index == 0) action = 'back';
          if (index == 1) action = 'home';
          if (index == 2) action = 'recents';
          if (index == 3) action = 'notifications';
          
          widget.signaling.sendRemoteControlCommand({
            'type': 'action',
            'action': action,
          });
          _showActionMessage('${action.toUpperCase()} action sent.');
        },
      ),
    );
  }
}
