import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../providers/call_provider.dart';
import '../../l10n/app_localizations.dart';

class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({super.key});

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  static String get _agoraAppId => dotenv.env['AGORA_APP_ID'] ?? '';

  int? _remoteUid;
  bool _localUserJoined = false;
  bool _muted = false;
  bool _cameraOff = false;
  late RtcEngine _engine;
  bool _hasEnded = false;

  @override
  void initState() {
    super.initState();
    _initAgora();
  }

  Future<void> _initAgora() async {
    final l10n = AppLocalizations.of(context);
    // 1. Request permissions
    final status = await [Permission.camera, Permission.microphone].request();
    if (status[Permission.camera] != PermissionStatus.granted ||
        status[Permission.microphone] != PermissionStatus.granted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.grant_camera_mic_permission ?? 'Please grant camera and microphone permissions to start the call',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      _handleEndCall();
      return;
    }

    // 2. Initialize RtcEngine
    final appId = _agoraAppId;
    if (appId.isEmpty) {
      debugPrint('[Agora] Missing AGORA_APP_ID in .env');
      _handleEndCall();
      return;
    }
    try {
      _engine = createAgoraRtcEngine();
      await _engine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));

      _engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            debugPrint('[Agora] local user ${connection.localUid} joined');
            setState(() {
              _localUserJoined = true;
            });
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            debugPrint('[Agora] remote user $remoteUid joined');
            setState(() {
              _remoteUid = remoteUid;
            });
          },
          onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
            debugPrint('[Agora] remote user $remoteUid left');
            setState(() {
              _remoteUid = null;
            });
            // Auto finish call when doctor disconnects
            _handleEndCall();
          },
          onError: (ErrorCodeType err, String msg) {
            debugPrint('[Agora] Error: $err - $msg');
          },
        ),
      );

      await _engine.enableVideo();
      
      // Enforce proper orientation and resolution so it's not cropped landscape
      await _engine.setVideoEncoderConfiguration(
        const VideoEncoderConfiguration(
          dimensions: VideoDimensions(width: 640, height: 360),
          orientationMode: OrientationMode.orientationModeAdaptive,
        ),
      );

      await _engine.startPreview();

      final provider = Provider.of<CallProvider>(context, listen: false);
      final token = provider.token;
      final channelName = provider.channelName;

      if (token == null || channelName == null) {
        throw Exception(l10n?.session_or_channel_missing ?? 'Session token or channel name not available');
      }

      await _engine.joinChannel(
        token: token,
        channelId: channelName,
        uid: 0,
        options: const ChannelMediaOptions(),
      );
    } catch (e) {
      debugPrint('[Agora] Initialization error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.video_call_init_failed(e.toString()) ?? 'Failed to initialize video call: $e',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
      _handleEndCall();
    }
  }

  Future<void> _handleEndCall() async {
    if (_hasEnded) return;
    _hasEnded = true;

    // Dispose Agora resources
    try {
      await _engine.leaveChannel();
      await _engine.release();
    } catch (e) {
      debugPrint('[Agora] Error during release: $e');
    }

    // Call Provider cleanup and hangup API
    final provider = Provider.of<CallProvider>(context, listen: false);
    await provider.endCall();

    if (mounted) {
      // Pop back to home/dashboard
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _onToggleMute() {
    setState(() {
      _muted = !_muted;
    });
    _engine.muteLocalAudioStream(_muted);
  }

  void _onToggleCamera() {
    setState(() {
      _cameraOff = !_cameraOff;
    });
    _engine.muteLocalVideoStream(_cameraOff);
  }

  void _onSwitchCamera() {
    _engine.switchCamera();
  }

  @override
  void dispose() {
    if (!_hasEnded) {
      _engine.leaveChannel();
      _engine.release();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final provider = Provider.of<CallProvider>(context);
    final doctorName = provider.currentDoctorName ?? (l10n?.specialist_doctor ?? 'Specialist Doctor');
    final channelName = provider.channelName;

    return WillPopScope(
      onWillPop: () async {
        await _handleEndCall();
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Remote Video (Full Screen)
            Center(
              child: _remoteVideoView(channelName),
            ),

            // Local Video (PiP overlay)
            Positioned(
              left: 20,
              top: 50,
              child: Container(
                width: 110,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white24, width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: _cameraOff
                      ? const Center(child: Icon(Icons.videocam_off_rounded, color: Colors.white, size: 28))
                      : (_localUserJoined
                          ? AgoraVideoView(
                              controller: VideoViewController(
                                rtcEngine: _engine,
                                canvas: const VideoCanvas(uid: 0),
                              ),
                            )
                          : const Center(child: CircularProgressIndicator(strokeWidth: 2))),
                ),
              ),
            ),

            // Top Status Bar (Doctor Name & Signal indicator)
            Positioned(
              right: 20,
              top: 50,
              left: 150,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            doctorName,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _remoteUid != null ? (l10n?.connected ?? 'Connected') : (l10n?.connecting_doctor ?? 'Connecting to doctor...'),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: _remoteUid != null ? Colors.green : Colors.orange,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.videocam_rounded, color: Colors.white70, size: 20),
                  ],
                ),
              ),
            ),

            // Call Control Panel (Bottom bar)
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.black87.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white12, width: 0.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Mute Audio button
                    _buildControlButton(
                      onPressed: _onToggleMute,
                      icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      color: _muted ? Colors.red.shade700 : Colors.white24,
                      iconColor: Colors.white,
                    ),
                    // Mute Video button
                    _buildControlButton(
                      onPressed: _onToggleCamera,
                      icon: _cameraOff ? Icons.videocam_off_rounded : Icons.videocam_rounded,
                      color: _cameraOff ? Colors.red.shade700 : Colors.white24,
                      iconColor: Colors.white,
                    ),
                    // Switch Camera button
                    _buildControlButton(
                      onPressed: _onSwitchCamera,
                      icon: Icons.cameraswitch_rounded,
                      color: Colors.white24,
                      iconColor: Colors.white,
                    ),
                    // End Call button
                    _buildControlButton(
                      onPressed: _handleEndCall,
                      icon: Icons.call_end_rounded,
                      color: Colors.red.shade700,
                      iconColor: Colors.white,
                      size: 56,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Display remote video stream
  Widget _remoteVideoView(String? channelName) {
    final l10n = AppLocalizations.of(context);
    if (_remoteUid != null && channelName != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine,
          canvas: VideoCanvas(uid: _remoteUid),
          connection: RtcConnection(channelId: channelName),
        ),
      );
    } else {
      return Container(
        color: const Color(0xFF0C0C0F),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0D47A1)),
            ),
            const SizedBox(height: 24),
            Text(
              l10n?.waiting_doctor_join ?? 'Waiting for the doctor to join the clinic...',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n?.please_do_not_close ?? 'Please do not close this page',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white.withValues(alpha: 0.4),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildControlButton({
    required VoidCallback onPressed,
    required IconData icon,
    required Color color,
    required Color iconColor,
    double size = 48,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, color: iconColor),
        iconSize: size * 0.5,
        padding: EdgeInsets.zero,
      ),
    );
  }
}
