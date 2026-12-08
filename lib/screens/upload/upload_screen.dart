import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';


// ============================================================
// PROGRESS-AWARE MULTIPART REQUEST
// ============================================================

class ProgressMultipartRequest extends http.MultipartRequest {
  ProgressMultipartRequest(
    String method,
    Uri url, {
    required this.onProgress,
  }) : super(method, url);

  final void Function(
    int bytesSent,
    int totalBytes,
  ) onProgress;

  @override
  http.ByteStream finalize() {
    final stream = super.finalize();

    final int totalBytes = contentLength;

    int bytesSent = 0;

    final Stream<List<int>> progressStream =
        stream.transform(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (
          List<int> data,
          EventSink<List<int>> sink,
        ) {
          bytesSent += data.length;

          onProgress(
            bytesSent,
            totalBytes,
          );

          sink.add(data);
        },
        handleError: (
          Object error,
          StackTrace stackTrace,
          EventSink<List<int>> sink,
        ) {
          sink.addError(
            error,
            stackTrace,
          );
        },
        handleDone: (
          EventSink<List<int>> sink,
        ) {
          onProgress(
            totalBytes,
            totalBytes,
          );

          sink.close();
        },
      ),
    );

    return http.ByteStream(
      progressStream,
    );
  }
}


// ============================================================
// UPLOAD SCREEN
// ============================================================

class UploadScreen extends StatefulWidget {
  const UploadScreen({
    super.key,
  });

  @override
  State<UploadScreen> createState() =>
      _UploadScreenState();
}


// ============================================================
// STATE
// ============================================================

class _UploadScreenState
    extends State<UploadScreen> {

  // ----------------------------------------------------------
  // TEXT CONTROLLERS
  // ----------------------------------------------------------

  final TextEditingController titleController =
      TextEditingController();

  final TextEditingController descriptionController =
      TextEditingController();


  // ----------------------------------------------------------
  // CATEGORY
  // ----------------------------------------------------------

  String? selectedCategory;


  // ----------------------------------------------------------
  // VIDEO
  // ----------------------------------------------------------

  XFile? selectedVideo;


  // ----------------------------------------------------------
  // UPLOAD / PROCESSING STATE
  // ----------------------------------------------------------

  bool isUploading = false;

  double uploadProgress = 0.0;

  int uploadedBytes = 0;

  int totalBytes = 0;

  String uploadStatusText = '';


  // ----------------------------------------------------------
  // IMAGE PICKER
  // ----------------------------------------------------------

  final ImagePicker _imagePicker =
      ImagePicker();


  // ----------------------------------------------------------
  // FASTAPI BACKEND
  // ----------------------------------------------------------

  static const String backendUrl =
      'http://10.0.2.2:8000';


  // ----------------------------------------------------------
  // CATEGORIES
  // ----------------------------------------------------------

  final List<String> categories = [
    'Programming',
    'Design',
    'AI & Data Science',
    'Photography',
    'Music',
    'Business',
    'Cooking',
    'Other',
  ];


  // ==========================================================
  // DISPOSE
  // ==========================================================

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();

    super.dispose();
  }


  // ==========================================================
  // SHOW MESSAGE
  // ==========================================================

  void showMessage(
    String message,
  ) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),

        behavior:
            SnackBarBehavior.floating,

        shape:
            RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(14),
        ),
      ),
    );
  }


  // ==========================================================
  // FORMAT FILE SIZE
  // ==========================================================

  String formatBytes(
    int bytes, {
    int decimals = 1,
  }) {
    if (bytes <= 0) {
      return '0 B';
    }

    const List<String> units = [
      'B',
      'KB',
      'MB',
      'GB',
    ];

    int unitIndex =
        (bytes.bitLength - 1) ~/ 10;

    if (unitIndex < 0) {
      unitIndex = 0;
    }

    if (unitIndex >= units.length) {
      unitIndex =
          units.length - 1;
    }

    final double value =
        bytes /
            (1 << (unitIndex * 10));

    return '${value.toStringAsFixed(decimals)} '
        '${units[unitIndex]}';
  }


  // ==========================================================
  // PICK VIDEO
  // ==========================================================

  Future<void> pickVideo() async {
    if (isUploading) {
      return;
    }

    try {
      final XFile? video =
          await _imagePicker.pickVideo(
        source: ImageSource.gallery,
      );

      if (video == null) {
        return;
      }

      final File videoFile =
          File(video.path);

      if (!await videoFile.exists()) {
        showMessage(
          'Unable to access the selected video.',
        );

        return;
      }

      final int fileSize =
          await videoFile.length();

      const int maxSize =
          500 * 1024 * 1024;

      if (fileSize > maxSize) {
        showMessage(
          'Video is too large. Maximum allowed size is 500 MB.',
        );

        return;
      }

      if (fileSize <= 0) {
        showMessage(
          'The selected video is empty.',
        );

        return;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        selectedVideo = video;

        uploadProgress = 0.0;

        uploadedBytes = 0;

        totalBytes = 0;

        uploadStatusText = '';
      });

      showMessage(
        'Video selected successfully. Fill in the details and continue.',
      );
    } catch (e) {
      debugPrint(
        'VIDEO PICK ERROR: $e',
      );

      showMessage(
        'Unable to select the video.',
      );
    }
  }


  // ==========================================================
  // UPDATE UPLOAD PROGRESS
  // ==========================================================

  void updateUploadProgress(
    int bytesSent,
    int total,
  ) {
    if (!mounted) {
      return;
    }

    if (total <= 0) {
      return;
    }

    final double progress =
        (bytesSent / total)
            .clamp(
              0.0,
              1.0,
            );

    setState(() {
      uploadedBytes = bytesSent;

      totalBytes = total;

      uploadProgress = progress;

      uploadStatusText =
          'Uploading... '
          '${(progress * 100).toStringAsFixed(0)}%';
    });
  }


  // ==========================================================
  // POLL VIDEO PROCESSING STATUS
  // ==========================================================
  //
  // Physical upload:
  //
  // Flutter → FastAPI
  //
  // Then:
  //
  // FastAPI → duplicate check
  //         → Gemini validation
  //         → credit reward
  //         → Firestore
  //
  // Flutter simply monitors the final result.
  // ==========================================================

  Future<void> pollVideoStatus({
    required String videoId,
    required String userId,
  }) async {

    const Duration pollInterval =
        Duration(seconds: 2);

    // 450 × 2 seconds ≈ 15 minutes.
    const int maxAttempts = 450;

    for (
      int attempt = 0;
      attempt < maxAttempts;
      attempt++
    ) {

      if (!mounted) {
        return;
      }

      try {
        final Uri statusUri =
            Uri.parse(
          '$backendUrl/video-status/$videoId',
        );

        final http.Response response =
            await http
                .get(statusUri)
                .timeout(
              const Duration(
                seconds: 15,
              ),
            );


        // ======================================================
        // SUCCESSFUL RESPONSE
        // ======================================================

        if (response.statusCode == 200) {

          final dynamic decoded =
              jsonDecode(
            response.body,
          );

          if (decoded is! Map<String, dynamic>) {
            await Future.delayed(
              pollInterval,
            );

            continue;
          }

          final Map<String, dynamic> data =
              decoded;

          final String status =
              data['status']
                      ?.toString()
                      .toLowerCase() ??
                  '';

          final int backendProgress =
              int.tryParse(
                    data['progress']
                            ?.toString() ??
                        '',
                  ) ??
                  0;

          debugPrint(
            'VIDEO STATUS: '
            '$videoId → '
            '$status '
            '($backendProgress%)',
          );


          // ====================================================
          // UPLOADING
          // ====================================================

          if (status == 'uploading') {

            if (mounted) {
              setState(() {
                uploadStatusText =
                    'Processing video...';
              });
            }

            await Future.delayed(
              pollInterval,
            );

            continue;
          }


          // ====================================================
          // PROCESSING
          // ====================================================

          if (status == 'processing') {

            if (mounted) {
              setState(() {
                uploadStatusText =
                    'Processing video...';
              });
            }

            await Future.delayed(
              pollInterval,
            );

            continue;
          }


          // ====================================================
          // ANALYZING
          // ====================================================

          if (status == 'analyzing') {

            if (mounted) {
              setState(() {
                uploadStatusText =
                    'AI is reviewing your skill...';
              });
            }

            await Future.delayed(
              pollInterval,
            );

            continue;
          }


          // ====================================================
          // APPROVED
          // ====================================================

          if (status == 'approved') {

            await handleApprovedVideo(
              data: data,
              userId: userId,
            );

            return;
          }


          // ====================================================
          // REJECTED
          // ====================================================

          if (status == 'rejected') {

            await handleRejectedVideo(
              data: data,
            );

            return;
          }


          // ====================================================
          // REVIEW
          // ====================================================

          if (status == 'review') {

            if (mounted) {
              setState(() {
                uploadStatusText =
                    'Video needs review.';
              });
            }

            showMessage(
              '🔎 Your video needs additional review.',
            );

            finishProcessing();

            return;
          }


          // ====================================================
          // ERROR
          // ====================================================

          if (status == 'error') {

            final String errorMessage =
                data['error']
                        ?.toString() ??
                    'Video processing failed.';

            if (mounted) {
              setState(() {
                uploadStatusText =
                    'Video processing failed.';
              });
            }

            showMessage(
              '❌ $errorMessage',
            );

            finishProcessing();

            return;
          }
        }

      } on TimeoutException {

        debugPrint(
          'VIDEO STATUS POLL TIMEOUT',
        );

      } on SocketException catch (e) {

        debugPrint(
          'VIDEO STATUS POLL SOCKET ERROR: $e',
        );

      } catch (e) {

        debugPrint(
          'VIDEO STATUS POLL ERROR: $e',
        );
      }


      // ========================================================
      // WAIT BEFORE NEXT POLL
      // ========================================================

      if (!mounted) {
        return;
      }

      await Future.delayed(
        pollInterval,
      );
    }


    // ==========================================================
    // MAXIMUM POLLING TIME REACHED
    // ==========================================================

    if (mounted) {

      showMessage(
        'Video processing is taking longer than expected. '
        'You can check its status later.',
      );

      finishProcessing(
        keepSelection: true,
      );
    }
  }


  // ==========================================================
  // HANDLE APPROVED VIDEO
  // ==========================================================

  Future<void> handleApprovedVideo({
    required Map<String, dynamic> data,
    required String userId,
  }) async {

    // ----------------------------------------------------------
    // CREDIT REWARD
    // ----------------------------------------------------------

    final dynamic creditReward =
        data['creditReward'];

    bool rewarded = false;

    int rewardAmount = 0;

    if (creditReward is Map) {

      rewarded =
          creditReward['rewarded'] == true;

      rewardAmount =
          int.tryParse(
                creditReward['amount']
                        ?.toString() ??
                    '0',
              ) ??
              0;
    }


    // ----------------------------------------------------------
    // UPDATE UI
    // ----------------------------------------------------------

    if (mounted) {

      setState(() {
        uploadStatusText =
            rewarded && rewardAmount > 0
                ? 'Skill approved! '
                  '+$rewardAmount credits'
                : 'Skill approved!';
      });
    }


    // ----------------------------------------------------------
    // FETCH LATEST CREDIT BALANCE
    // ----------------------------------------------------------

    int? latestCredits;

    try {

      final DocumentSnapshot<
          Map<String, dynamic>> userDocument =
          await FirebaseFirestore
              .instance
              .collection('users')
              .doc(userId)
              .get(
                const GetOptions(
                  source:
                      Source.server,
                ),
              );

      if (userDocument.exists) {

        final Map<String, dynamic> userData =
            userDocument.data() ??
                {};

        final dynamic credits =
            userData['credits'];

        latestCredits =
            int.tryParse(
          credits?.toString() ?? '',
        );

        debugPrint(
          'UPDATED USER CREDITS: '
          '$latestCredits',
        );
      }

    } catch (e) {

      debugPrint(
        'CREDIT REFRESH ERROR: $e',
      );
    }


    // ----------------------------------------------------------
    // APPROVAL MESSAGE
    // ----------------------------------------------------------

    if (rewarded && rewardAmount > 0) {

      if (latestCredits != null) {

        showMessage(
          '🎉 Skill approved! '
          '+$rewardAmount credits earned. '
          'Your balance is now $latestCredits.',
        );

      } else {

        showMessage(
          '🎉 Skill approved! '
          '+$rewardAmount credits earned.',
        );
      }

    } else {

      showMessage(
        '🎉 Skill approved and published for exchange.',
      );
    }


    // ----------------------------------------------------------
    // FINISH
    // ----------------------------------------------------------

    finishProcessing();
  }


  // ==========================================================
  // HANDLE REJECTED VIDEO
  // ==========================================================

  Future<void> handleRejectedVideo({
    required Map<String, dynamic> data,
  }) async {

    // ----------------------------------------------------------
    // DUPLICATE CONTENT
    // ----------------------------------------------------------

    final bool duplicateContent =
        data['duplicateContent'] == true;

    final String duplicateReason =
        data['duplicateReason']
                ?.toString() ??
            '';


    // ----------------------------------------------------------
    // REJECTION REASON
    // ----------------------------------------------------------

    final String error =
        data['error']
                ?.toString() ??
            '';


    // ----------------------------------------------------------
    // CREDIT REWARD
    // ----------------------------------------------------------

    final dynamic creditReward =
        data['creditReward'];

    int rewardAmount = 0;

    if (creditReward is Map) {

      rewardAmount =
          int.tryParse(
                creditReward['amount']
                        ?.toString() ??
                    '0',
              ) ??
              0;
    }


    // ==========================================================
    // DUPLICATE VIDEO
    // ==========================================================

    if (duplicateContent) {

      if (mounted) {

        setState(() {
          uploadStatusText =
              'Duplicate video rejected';
        });
      }

      debugPrint(
        'DUPLICATE VIDEO REJECTED: '
        '$duplicateReason',
      );

      showMessage(
        '⚠️ This exact video has already '
        'been contributed to Skill Exchange.',
      );

      finishProcessing();

      return;
    }


    // ==========================================================
    // NORMAL AI REJECTION
    // ==========================================================

    if (mounted) {

      setState(() {
        uploadStatusText =
            'Skill video rejected.';
      });
    }


    if (error.isNotEmpty) {

      showMessage(
        '❌ Video rejected: $error',
      );

    } else {

      showMessage(
        '❌ Your video was not approved '
        'as a Skill Exchange contribution.',
      );
    }


    debugPrint(
      'VIDEO REJECTED. '
      'Credit reward: $rewardAmount',
    );


    finishProcessing();
  }


  // ==========================================================
  // FINISH PROCESSING
  // ==========================================================

  void finishProcessing({
    bool keepSelection = false,
  }) {

    if (!mounted) {
      return;
    }

    setState(() {
      isUploading = false;
    });


    // ----------------------------------------------------------
    // CLEAR FORM AFTER SHORT DELAY
    // ----------------------------------------------------------

    if (!keepSelection) {

      Future.delayed(
        const Duration(
          milliseconds: 1200,
        ),
        () {

          if (!mounted) {
            return;
          }

          titleController.clear();

          descriptionController.clear();

          setState(() {

            selectedVideo = null;

            selectedCategory = null;

            uploadProgress = 0.0;

            uploadedBytes = 0;

            totalBytes = 0;

            uploadStatusText = '';
          });
        },
      );
    }
  }


  // ==========================================================
  // UPLOAD VIDEO
  // ==========================================================

  Future<void> uploadVideo() async {

    // ----------------------------------------------------------
    // VIDEO
    // ----------------------------------------------------------

    if (selectedVideo == null) {

      showMessage(
        'Please select a video first.',
      );

      return;
    }


    // ----------------------------------------------------------
    // TITLE
    // ----------------------------------------------------------

    if (titleController.text
        .trim()
        .isEmpty) {

      showMessage(
        'Please enter a skill title.',
      );

      return;
    }


    // ----------------------------------------------------------
    // CATEGORY
    // ----------------------------------------------------------

    if (selectedCategory == null) {

      showMessage(
        'Please select a category.',
      );

      return;
    }


    // ----------------------------------------------------------
    // DESCRIPTION
    // ----------------------------------------------------------

    if (descriptionController.text
        .trim()
        .isEmpty) {

      showMessage(
        'Please enter a description.',
      );

      return;
    }


    // ----------------------------------------------------------
    // AUTHENTICATION
    // ----------------------------------------------------------

    final User? user =
        FirebaseAuth
            .instance
            .currentUser;

    if (user == null) {

      showMessage(
        'Please log in before uploading a video.',
      );

      return;
    }


    // ----------------------------------------------------------
    // VIDEO FILE
    // ----------------------------------------------------------

    final File videoFile =
        File(
      selectedVideo!.path,
    );


    if (!await videoFile.exists()) {

      showMessage(
        'The selected video could not be accessed.',
      );

      return;
    }


    // ----------------------------------------------------------
    // FILE SIZE
    // ----------------------------------------------------------

    final int localFileSize =
        await videoFile.length();

    if (localFileSize <= 0) {

      showMessage(
        'The selected video is empty.',
      );

      return;
    }


    // ----------------------------------------------------------
    // START UI
    // ----------------------------------------------------------

    setState(() {

      isUploading = true;

      uploadProgress = 0.0;

      uploadedBytes = 0;

      totalBytes = 0;

      uploadStatusText =
          'Preparing upload...';
    });


    // ----------------------------------------------------------
    // GENERATE VIDEO ID
    // ----------------------------------------------------------
    //
    // We generate only the ID here.
    //
    // Flutter does NOT create the Firestore document.
    //
    // FastAPI owns the videoUploads document.
    // ----------------------------------------------------------

    final String videoId =
        FirebaseFirestore
            .instance
            .collection('videoUploads')
            .doc()
            .id;


    final String fileName =
        selectedVideo!.name;


    // ----------------------------------------------------------
    // BACKEND URI
    // ----------------------------------------------------------

    final Uri uri =
        Uri.parse(
      '$backendUrl/upload-video',
    );


    // ----------------------------------------------------------
    // HTTP CLIENT
    // ----------------------------------------------------------

    final http.Client client =
        http.Client();


    try {

      // ========================================================
      // CREATE REQUEST
      // ========================================================

      final ProgressMultipartRequest request =
          ProgressMultipartRequest(
        'POST',
        uri,
        onProgress:
            updateUploadProgress,
      );


      // ========================================================
      // FORM FIELDS
      // ========================================================

      request.fields['user_id'] =
          user.uid;

      request.fields['video_id'] =
          videoId;

      request.fields['title'] =
          titleController.text
              .trim();

      request.fields['description'] =
          descriptionController.text
              .trim();

      request.fields['category'] =
          selectedCategory!;


      // ========================================================
      // VIDEO FILE
      // ========================================================

      final http.MultipartFile
          multipartFile =
          await http.MultipartFile
              .fromPath(
        'video',
        videoFile.path,
        filename: fileName,
      );

      request.files.add(
        multipartFile,
      );


      // ========================================================
      // DEBUG
      // ========================================================

      debugPrint(
        '========================================',
      );

      debugPrint(
        'VIDEO UPLOAD START',
      );

      debugPrint(
        'Backend URL: $uri',
      );

      debugPrint(
        'Video ID: $videoId',
      );

      debugPrint(
        'File Name: $fileName',
      );

      debugPrint(
        'File Size: '
        '${formatBytes(localFileSize)}',
      );

      debugPrint(
        '========================================',
      );


      // ========================================================
      // REQUEST SIZE
      // ========================================================

      final int requestSize =
          request.contentLength;

      if (mounted) {

        setState(() {

          totalBytes =
              requestSize > 0
                  ? requestSize
                  : localFileSize;

          uploadStatusText =
              'Uploading... 0%';
        });
      }


      // ========================================================
      // SEND REQUEST
      // ========================================================

      final http.StreamedResponse
          streamedResponse =
          await client
              .send(request)
              .timeout(
            const Duration(
              minutes: 15,
            ),
          );


      // ========================================================
      // READ RESPONSE
      // ========================================================

      final http.Response response =
          await http.Response
              .fromStream(
        streamedResponse,
      );


      debugPrint(
        'Backend response status: '
        '${response.statusCode}',
      );

      debugPrint(
        'Backend response: '
        '${response.body}',
      );


      // ========================================================
      // HTTP STATUS
      // ========================================================

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {

        throw Exception(
          'Backend upload failed with status '
          '${response.statusCode}: '
          '${response.body}',
        );
      }


      // ========================================================
      // DECODE
      // ========================================================

      final dynamic decoded =
          jsonDecode(
        response.body,
      );


      if (decoded is! Map<String, dynamic>) {

        throw Exception(
          'Invalid response received from video server.',
        );
      }


      final Map<String, dynamic>
          responseData =
          decoded;


      // ========================================================
      // SUCCESS
      // ========================================================

      if (responseData['success'] != true) {

        throw Exception(
          responseData['message']
                  ?.toString() ??
              'Video upload failed.',
        );
      }


      // ========================================================
      // PHYSICAL UPLOAD COMPLETE
      // ========================================================
      //
      // IMPORTANT:
      //
      // 100% here means the file reached FastAPI.
      //
      // It does NOT mean AI validation is finished.
      // ========================================================

      if (mounted) {

        setState(() {

          uploadProgress = 1.0;

          uploadedBytes =
              totalBytes > 0
                  ? totalBytes
                  : localFileSize;

          uploadStatusText =
              'Processing video...';
        });
      }


      // ========================================================
      // BACKEND VIDEO ID
      // ========================================================

      final String backendVideoId =
          responseData['videoId']
                  ?.toString() ??
              videoId;


      final String backendStatus =
          responseData['status']
                  ?.toString()
                  .toLowerCase() ??
              'processing';


      debugPrint(
        'BACKEND VIDEO ID: '
        '$backendVideoId',
      );

      debugPrint(
        'INITIAL BACKEND STATUS: '
        '$backendStatus',
      );


      // ========================================================
      // START STATUS MONITORING
      // ========================================================

      unawaited(
        pollVideoStatus(
          videoId:
              backendVideoId,
          userId:
              user.uid,
        ),
      );


      // ========================================================
      // USER MESSAGE
      // ========================================================

      showMessage(
        '✅ Video uploaded. '
        'AI validation has started.',
      );


      // ========================================================
      // DO NOT CLEAR FORM HERE
      // ========================================================
      //
      // The form remains visible until:
      //
      // approved
      // rejected
      // review
      // error
      //
      // ========================================================

    } on TimeoutException {

      debugPrint(
        'VIDEO UPLOAD TIMEOUT',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        isUploading = false;

        uploadProgress = 0.0;

        uploadedBytes = 0;

        totalBytes = 0;

        uploadStatusText = '';
      });

      showMessage(
        'Upload timed out. Please check the connection and try again.',
      );


    } on SocketException catch (e) {

      debugPrint(
        'VIDEO UPLOAD SOCKET ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        isUploading = false;

        uploadProgress = 0.0;

        uploadedBytes = 0;

        totalBytes = 0;

        uploadStatusText = '';
      });

      showMessage(
        'Could not connect to the video server.',
      );


    } catch (e) {

      debugPrint(
        'VIDEO UPLOAD ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {

        isUploading = false;

        uploadProgress = 0.0;

        uploadedBytes = 0;

        totalBytes = 0;

        uploadStatusText = '';
      });

      showMessage(
        'Video upload failed. Please try again.',
      );

    } finally {

      client.close();
    }
  }


  // ==========================================================
  // VIDEO TITLE
  // ==========================================================

  String get videoTitle {

    if (selectedVideo == null) {
      return 'Upload your skill video';
    }

    return selectedVideo!.name;
  }


  // ==========================================================
  // VIDEO SUBTITLE
  // ==========================================================

  String get videoSubtitle {

    if (selectedVideo == null) {

      return 'MP4, MOV or AVI • Up to 500 MB';
    }


    final double sizeInMb =
        File(
          selectedVideo!.path,
        ).lengthSync() /
        (1024 * 1024);


    if (isUploading) {

      if (uploadProgress >= 1.0) {

        return 'Upload complete • AI validation in progress';
      }

      if (totalBytes > 0) {

        return '${formatBytes(uploadedBytes)} / '
            '${formatBytes(totalBytes)}';
      }

      return 'Preparing upload...';
    }


    return '${sizeInMb.toStringAsFixed(1)} MB • Ready to upload';
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(
      backgroundColor:
          const Color(0xFFF5F7FA),

      body: SafeArea(
        child: SingleChildScrollView(
          padding:
              const EdgeInsets.fromLTRB(
            20,
            20,
            20,
            30,
          ),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [

              // ==================================================
              // TITLE
              // ==================================================

              const Text(
                'Share a Skill',

                style: TextStyle(
                  fontSize: 30,

                  fontWeight:
                      FontWeight.w800,

                  color:
                      Color(0xFF172B4D),
                ),
              ),

              const SizedBox(
                height: 6,
              ),

              const Text(
                'Teach something useful and earn credits.',

                style: TextStyle(
                  fontSize: 15,

                  color:
                      Color(0xFF667085),
                ),
              ),

              const SizedBox(
                height: 24,
              ),


              // ==================================================
              // VIDEO PICKER
              // ==================================================

              GestureDetector(
                onTap:
                    isUploading
                        ? null
                        : pickVideo,

                child: Container(
                  width:
                      double.infinity,

                  height: 190,

                  decoration:
                      BoxDecoration(
                    color:
                        Colors.white,

                    borderRadius:
                        BorderRadius.circular(
                      22,
                    ),

                    border:
                        Border.all(
                      color:
                          const Color(
                        0xFFD9E2F2,
                      ),
                    ),
                  ),

                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,

                    children: [

                      Container(
                        padding:
                            const EdgeInsets.all(
                          16,
                        ),

                        decoration:
                            BoxDecoration(
                          color:
                              const Color(
                            0xFFE8F0FF,
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            18,
                          ),
                        ),

                        child:
                            const Icon(
                          Icons
                              .video_call_outlined,

                          size: 34,

                          color:
                              Color(
                            0xFF1769E0,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      Text(
                        videoTitle,

                        maxLines: 1,

                        overflow:
                            TextOverflow.ellipsis,

                        textAlign:
                            TextAlign.center,

                        style:
                            const TextStyle(
                          fontSize: 17,

                          fontWeight:
                              FontWeight.w700,

                          color:
                              Color(
                            0xFF172B4D,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 5,
                      ),

                      Text(
                        videoSubtitle,

                        style:
                            const TextStyle(
                          fontSize: 12,

                          color:
                              Color(
                            0xFF98A2B3,
                          ),
                        ),
                      ),


                      // ==================================================
                      // UPLOAD / PROCESSING PROGRESS
                      // ==================================================

                      if (isUploading) ...[

                        const SizedBox(
                          height: 12,
                        ),

                        Padding(
                          padding:
                              const EdgeInsets
                                  .symmetric(
                            horizontal: 35,
                          ),

                          child: Column(
                            children: [

                              ClipRRect(
                                borderRadius:
                                    BorderRadius
                                        .circular(
                                  10,
                                ),

                                child:
                                    LinearProgressIndicator(
                                  value:
                                      uploadProgress,

                                  minHeight: 5,

                                  backgroundColor:
                                      const Color(
                                    0xFFE4E7EC,
                                  ),

                                  valueColor:
                                      const AlwaysStoppedAnimation<
                                          Color>(
                                    Color(
                                      0xFF1769E0,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(
                                height: 7,
                              ),

                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,

                                children: [

                                  Expanded(
                                    child: Text(
                                      uploadStatusText,

                                      overflow:
                                          TextOverflow
                                              .ellipsis,

                                      style:
                                          const TextStyle(
                                        fontSize: 11,

                                        fontWeight:
                                            FontWeight.w600,

                                        color:
                                            Color(
                                          0xFF1769E0,
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(
                                    width: 8,
                                  ),

                                  Text(
                                    '${(uploadProgress * 100).toStringAsFixed(0)}%',

                                    style:
                                        const TextStyle(
                                      fontSize: 11,

                                      fontWeight:
                                          FontWeight.w700,

                                      color:
                                          Color(
                                        0xFF667085,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),


              const SizedBox(
                height: 24,
              ),


              // ==================================================
              // SKILL TITLE
              // ==================================================

              const Text(
                'Skill title',

                style: TextStyle(
                  fontSize: 14,

                  fontWeight:
                      FontWeight.w700,

                  color:
                      Color(0xFF344054),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              TextField(
                controller:
                    titleController,

                enabled:
                    !isUploading,

                decoration:
                    InputDecoration(
                  hintText:
                      'e.g. Build a Flutter Login Screen',

                  filled: true,

                  fillColor:
                      Colors.white,

                  prefixIcon:
                      const Icon(
                    Icons.title_rounded,

                    color:
                        Color(
                      0xFF667085,
                    ),
                  ),

                  border:
                      OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),

                    borderSide:
                        BorderSide.none,
                  ),
                ),
              ),


              const SizedBox(
                height: 20,
              ),


              // ==================================================
              // CATEGORY
              // ==================================================

              const Text(
                'Category',

                style: TextStyle(
                  fontSize: 14,

                  fontWeight:
                      FontWeight.w700,

                  color:
                      Color(0xFF344054),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 16,
                ),

                decoration:
                    BoxDecoration(
                  color:
                      Colors.white,

                  borderRadius:
                      BorderRadius.circular(
                    16,
                  ),
                ),

                child:
                    DropdownButtonHideUnderline(
                  child:
                      DropdownButton<String>(
                    value:
                        selectedCategory,

                    hint:
                        const Text(
                      'Select a category',

                      style:
                          TextStyle(
                        color:
                            Color(
                          0xFF98A2B3,
                        ),
                      ),
                    ),

                    isExpanded:
                        true,

                    icon:
                        const Icon(
                      Icons
                          .keyboard_arrow_down_rounded,
                    ),

                    items:
                        categories
                            .map(
                      (
                        String category,
                      ) {
                        return DropdownMenuItem<
                            String>(
                          value:
                              category,

                          child:
                              Text(
                            category,
                          ),
                        );
                      },
                    ).toList(),

                    onChanged:
                        isUploading
                            ? null
                            : (
                                String? value,
                              ) {
                                setState(() {
                                  selectedCategory =
                                      value;
                                });
                              },
                  ),
                ),
              ),


              const SizedBox(
                height: 20,
              ),


              // ==================================================
              // DESCRIPTION
              // ==================================================

              const Text(
                'Description',

                style: TextStyle(
                  fontSize: 14,

                  fontWeight:
                      FontWeight.w700,

                  color:
                      Color(0xFF344054),
                ),
              ),

              const SizedBox(
                height: 8,
              ),

              TextField(
                controller:
                    descriptionController,

                enabled:
                    !isUploading,

                maxLines: 5,

                decoration:
                    InputDecoration(
                  hintText:
                      'Briefly explain what learners will learn...',

                  filled: true,

                  fillColor:
                      Colors.white,

                  alignLabelWithHint:
                      true,

                  border:
                      OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),

                    borderSide:
                        BorderSide.none,
                  ),
                ),
              ),


              const SizedBox(
                height: 24,
              ),


              // ==================================================
              // AI INFORMATION
              // ==================================================

              Container(
                padding:
                    const EdgeInsets.all(
                  16,
                ),

                decoration:
                    BoxDecoration(
                  color:
                      const Color(
                    0xFFEFF6FF,
                  ),

                  borderRadius:
                      BorderRadius.circular(
                    18,
                  ),

                  border:
                      Border.all(
                    color:
                        const Color(
                      0xFFD6E7FF,
                    ),
                  ),
                ),

                child: const Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [

                    Icon(
                      Icons.auto_awesome,

                      color:
                          Color(
                        0xFF1769E0,
                      ),
                    ),

                    SizedBox(
                      width: 12,
                    ),

                    Expanded(
                      child: Text(
                        'Your video will be reviewed by our '
                        'AI-powered skill validation system '
                        'before it is published.',

                        style:
                            TextStyle(
                          fontSize: 13,

                          height: 1.4,

                          color:
                              Color(
                            0xFF344054,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),


              const SizedBox(
                height: 28,
              ),


              // ==================================================
              // CONTINUE BUTTON
              // ==================================================

              SizedBox(
                width:
                    double.infinity,

                height: 54,

                child:
                    ElevatedButton(
                  onPressed:
                      isUploading
                          ? null
                          : uploadVideo,

                  style:
                      ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(
                      0xFF1769E0,
                    ),

                    foregroundColor:
                        Colors.white,

                    elevation: 0,

                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(
                        16,
                      ),
                    ),
                  ),

                  child:
                      isUploading
                          ? const SizedBox(
                              height: 22,

                              width: 22,

                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2,

                                color:
                                    Colors.white,
                              ),
                            )
                          : const Text(
                              'Continue',

                              style:
                                  TextStyle(
                                fontSize: 16,

                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}