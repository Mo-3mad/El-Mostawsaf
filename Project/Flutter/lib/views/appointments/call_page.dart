import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../l10n/app_localizations.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CallPage extends StatefulWidget {
  final String channelName;
  final String otherPartyName;
  final String? appointmentId;

  const CallPage({
    super.key,
    required this.channelName,
    this.otherPartyName = '',
    this.appointmentId,
  });

  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  int? _remoteUid;
  bool _localUserJoined = false;
  bool _remoteUserJoined = false;
  late final RtcEngine _engine;
  bool _isInitialized = false;

  // Media toggles
  bool _isMicMuted = false;
  bool _isCameraMuted = false;
  bool _isFrontCamera = true;

  @override
  void initState() {
    super.initState();
    _initAgora();
  }

  Future<void> _initAgora() async {
    // 1. Request Camera and Microphone permissions
    Map<Permission, PermissionStatus> statuses = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    if (statuses[Permission.camera] != PermissionStatus.granted ||
        statuses[Permission.microphone] != PermissionStatus.granted) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.grant_camera_mic_permission ?? 'Please grant camera and microphone permissions to start the call',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        Navigator.pop(context);
      }
      return;
    }

    // 2. Fetch secure Agora token and App ID from Backend API
    String token = '';
    String appId = dotenv.env['AGORA_APP_ID'] ?? '';

    try {
      final dio = Dio();
      final response = await dio.get(
        'https://el-mostawsaf-backend.vercel.app/api/agora/token',
        queryParameters: {
          'channelName': widget.channelName,
          'uid': 0,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        final resData = response.data;
        if (resData['success'] == true) {
          token = resData['token'] ?? '';
          appId = resData['appId'] ?? appId;
          debugPrint('[Agora] Dynamic Token and App ID loaded successfully');
        }
      }
    } catch (e) {
      debugPrint('[Agora] Failed to fetch dynamic token from backend: $e. Falling back to default testing credentials.');
    }

    // 3. Instantiate and configure the official Agora Engine
    try {
      _engine = createAgoraRtcEngine();
      await _engine.initialize(RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));

      _engine.registerEventHandler(
        RtcEngineEventHandler(
          onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
            debugPrint('[Agora] Local user ${connection.localUid} joined channel');
            if (mounted) {
              setState(() {
                _localUserJoined = true;
              });
            }
          },
          onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
            debugPrint('[Agora] Remote user $remoteUid joined');
            if (mounted) {
              setState(() {
                _remoteUid = remoteUid;
                _remoteUserJoined = true;
              });
            }
          },
          onUserOffline: (RtcConnection connection, int remoteUid, UserOfflineReasonType reason) {
            debugPrint('[Agora] Remote user $remoteUid left');
            if (mounted) {
              setState(() {
                _remoteUid = null;
              });
            }
          },
        ),
      );

      // Enable active media streams
      await _engine.enableVideo();
      
      // Enforce proper orientation and resolution so it's not cropped landscape
      await _engine.setVideoEncoderConfiguration(
        const VideoEncoderConfiguration(
          dimensions: VideoDimensions(width: 640, height: 360),
          orientationMode: OrientationMode.orientationModeAdaptive,
        ),
      );

      await _engine.startPreview();

      // Join room with dynamic fetched token & App ID
      await _engine.joinChannel(
        token: token,
        channelId: widget.channelName,
        uid: 0,
        options: const ChannelMediaOptions(
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ),
      );

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      debugPrint('[Agora] Native Exception: $e');
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n?.video_call_init_failed(e.toString()) ?? 'Failed to initialize video call: $e',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    _cleanupAgora();
    super.dispose();
  }

  bool _statusUpdated = false;

  Future<void> _cleanupAgora() async {
    try {
      await _engine.leaveChannel();
      await _engine.stopPreview();
      await _engine.release();
    } catch (e) {
      debugPrint('[Agora] Error disposing engine: $e');
    }

    if (widget.appointmentId != null && _remoteUserJoined && !_statusUpdated) {
      _statusUpdated = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');
        if (token != null) {
          final dio = Dio();
          await dio.patch(
            'https://el-mostawsaf-backend.vercel.app/api/appointments/${widget.appointmentId}/status',
            data: {'status': 'completed'},
            options: Options(
              headers: {'Authorization': 'Bearer $token'},
            ),
          );
          debugPrint('[CallPage] ✅ Appointment marked as completed in cleanup');
        }
      } catch (e) {
        debugPrint('[CallPage] ❌ Failed to mark appointment as completed: $e');
      }
    }
  }

  // Toggles & Control Callbacks
  Future<void> _toggleMic() async {
    setState(() {
      _isMicMuted = !_isMicMuted;
    });
    await _engine.muteLocalAudioStream(_isMicMuted);
  }

  Future<void> _toggleCamera() async {
    setState(() {
      _isCameraMuted = !_isCameraMuted;
    });
    await _engine.muteLocalVideoStream(_isCameraMuted);
  }

  Future<void> _switchCamera() async {
    await _engine.switchCamera();
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
  }

  Future<void> _endCall() async {
    await _cleanupAgora();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  // Render Helpers
  Widget _renderLocalPreview() {
    if (_isCameraMuted) {
      return Container(
        color: Colors.grey[900],
        child: const Center(
          child: Icon(Icons.videocam_off, color: Colors.white60, size: 28),
        ),
      );
    }
    return AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: _engine,
        canvas: const VideoCanvas(uid: 0),
      ),
    );
  }

  Widget _renderRemoteVideo() {
    if (_remoteUid != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine,
          canvas: VideoCanvas(uid: _remoteUid),
          connection: RtcConnection(channelId: widget.channelName),
        ),
      );
    } else {
      return Container(
        color: const Color(0xFF0D0E15),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
              ),
              const SizedBox(height: 24),
              Text(
                AppLocalizations.of(context)?.waiting_other_party ?? 'Waiting for the other party to join...',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context)?.room_name_prefix(widget.channelName) ?? 'Room: ${widget.channelName}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 12,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: !_isInitialized
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppLocalizations.of(context)?.starting_instant_call ?? 'Starting instant video call...',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              )
            : Stack(
                children: [
                  // 1. Fullscreen Remote Video Call Stream
                  Positioned.fill(child: _renderRemoteVideo()),

                  // 2. Elegant floating top bar with other party name
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Colors.greenAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                widget.otherPartyName.isNotEmpty
                                    ? widget.otherPartyName
                                    : (AppLocalizations.of(context)?.instant_consultation ?? 'Instant Consultation'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                          Text(
                            _remoteUid != null
                                ? (AppLocalizations.of(context)?.connected ?? 'Connected')
                                : (AppLocalizations.of(context)?.waiting ?? 'Waiting'),
                            style: TextStyle(
                              color: _remoteUid != null ? Colors.greenAccent : Colors.white60,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Floating local user PiP (Picture in Picture) preview
                  if (_localUserJoined)
                    Positioned(
                      top: 90,
                      right: 16,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 120,
                          height: 180,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white24, width: 2),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: _renderLocalPreview(),
                        ),
                      ),
                    ),

                  // 4. Premium semi-transparent controls bar at bottom
                  Positioned(
                    bottom: 30,
                    left: 20,
                    right: 20,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1F28).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            )
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Microphone Toggle
                            _buildControlCircle(
                              icon: _isMicMuted ? Icons.mic_off : Icons.mic,
                              iconColor: _isMicMuted ? Colors.white : Colors.white70,
                              bgColor: _isMicMuted ? Colors.redAccent[700] : Colors.white.withValues(alpha: 0.1),
                              onPressed: _toggleMic,
                            ),
                            const SizedBox(width: 20),

                            // Camera Toggle
                            _buildControlCircle(
                              icon: _isCameraMuted ? Icons.videocam_off : Icons.videocam,
                              iconColor: _isCameraMuted ? Colors.white : Colors.white70,
                              bgColor: _isCameraMuted ? Colors.redAccent[700] : Colors.white.withValues(alpha: 0.1),
                              onPressed: _toggleCamera,
                            ),
                            const SizedBox(width: 20),

                            // Front/Back Camera Switcher
                            _buildControlCircle(
                              icon: Icons.flip_camera_ios,
                              iconColor: Colors.white70,
                              bgColor: Colors.white.withValues(alpha: 0.1),
                              onPressed: _switchCamera,
                            ),
                            const SizedBox(width: 30),

                            // End Call (Decline/Hangup) Action
                            FloatingActionButton(
                              onPressed: _endCall,
                              backgroundColor: Colors.redAccent[700],
                              elevation: 4,
                              child: const Icon(
                                Icons.call_end,
                                size: 28,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildControlCircle({
    required IconData icon,
    required Color? iconColor,
    required Color? bgColor,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(25),
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: bgColor,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: iconColor,
          size: 24,
        ),
      ),
    );
  }
}
