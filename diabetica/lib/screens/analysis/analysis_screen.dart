import 'package:diabetica/screens/analysis/analysis_report/analysis_report_screen.dart';
import 'package:diabetica/utils/platform_image.dart';
import 'package:diabetica/widgets/custom_appbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';
import '../../widgets/custom_button.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  XFile? _selectedImage;
  bool _isAnalyzing = false;

  // Only TIF images, 5 MB or smaller, are accepted for analysis.
  static const int _maxImageBytes = 5 * 1024 * 1024; // 5 MB

  /// Bottom sheet with the three image-source choices.
  Future<void> _showImageSourceSheet() async {
    if (_isAnalyzing) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.folder_open, color: AppTheme.primaryColor),
              title: const Text('Select from files & gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickFromFiles();
              },
            ),
            ListTile(
              leading: const Icon(Icons.close, color: Colors.redAccent),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(sheetContext),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Browse Files/gallery via the system document picker, filtered to TIF.
  /// image_picker's gallery can't list .tif on Android (not a displayable
  /// MIME type), so file_picker is used for this path.
  Future<void> _pickFromFiles() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['tif', 'tiff'],
      withData: kIsWeb, // web has no file path; we need the bytes
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.single;

    final XFile image;
    if (kIsWeb) {
      if (picked.bytes == null) {
        _showError('Could not read the selected file.');
        return;
      }
      image = XFile.fromData(picked.bytes!, name: picked.name);
    } else {
      if (picked.path == null) {
        _showError('Could not read the selected file.');
        return;
      }
      image = XFile(picked.path!, name: picked.name);
    }

    await _acceptImage(image);
  }

  /// Enforce TIF-only + 5 MB limit before accepting an image.
  Future<void> _acceptImage(XFile image) async {
    final name = image.name.toLowerCase();
    if (!name.endsWith('.tif') && !name.endsWith('.tiff')) {
      _showError('Only TIF format images are allowed.');
      return;
    }

    final int size = await image.length();
    if (size > _maxImageBytes) {
      _showError('Image must be 5 MB or smaller.');
      return;
    }

    if (mounted) setState(() => _selectedImage = image);
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.error),
    );
  }

  void _startAnalysis() async {
    if (_selectedImage != null) {
      setState(() => _isAnalyzing = true);
      try {
        final rawResponse = await ApiService.predict(_selectedImage!);
        final prediction = rawResponse['ml_result'] as Map<String, dynamic>;
        
        // Use risk_level from backend (it's now part of ml_result schema)
        final computedRisk = prediction['risk_level'] as String? ?? 'Low';
        
        // Save scan to DB silently
        try {
          await ApiService.saveScan({
            'ml_result': prediction,
            'risk_level': computedRisk,
            'image_name': _selectedImage!.name,
          }, image: _selectedImage);
        } catch (e) {
          debugPrint('Failed to save scan: $e');
        }
        
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AnalysisReportScreen(
                retinalImage: _selectedImage!,
                predictionData: prediction,
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Analysis failed: ${e.toString().replaceFirst('Exception: ', '')}'),
              backgroundColor: AppTheme.error,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isAnalyzing = false);
      }
    }
  }

  void _removeImage() {
    setState(() {
      _selectedImage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Block back while a request is in flight, or while an image is selected
      // (first back clears the picture instead of leaving the screen).
      canPop: _selectedImage == null && !_isAnalyzing,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isAnalyzing) return;
        if (_selectedImage != null) _removeImage();
      },
      child: Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: const CustomAppBar(
        title: 'Analysis',
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              const Text(
                'Capture Your Retinal Image',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Ensure you are in a well-lit room and hold the camera steady for the most accurate analysis.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 30),
              GestureDetector(
                onTap: _showImageSourceSheet,
                child: Container(
                  width: double.infinity,
                  height: 320,
                  decoration: BoxDecoration(
                    gradient: _selectedImage == null
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppTheme.primaryColor.withOpacity(0.05),
                              AppTheme.primaryColor.withOpacity(0.02),
                            ],
                          )
                        : null,
                    color: _selectedImage != null ? Colors.black : null,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _selectedImage != null
                          ? AppTheme.primaryColor
                          : AppTheme.primaryColor.withOpacity(0.3),
                      width: _selectedImage != null ? 3 : 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _selectedImage != null
                            ? AppTheme.primaryColor.withOpacity(0.2)
                            : Colors.black.withOpacity(0.05),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_selectedImage != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: PlatformImage(
                          imageSource: _selectedImage!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      )
                    else
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 170,
                            height: 170,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.primaryColor.withOpacity(0.3),
                                width: 3,
                              ),
                            ),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.cloud_upload_outlined,
                                  size: 60,
                                  color: AppTheme.primaryColor.withOpacity(0.5),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Upload your image here',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to choose an image (TIF only, max 5 MB)',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textLight,
                            ),
                          ),
                        ],
                      ),
                    if (_selectedImage != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _removeImage,
                            borderRadius: BorderRadius.circular(25),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_selectedImage != null)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.success,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(
                                Icons.check_circle,
                                color: Colors.white,
                                size: 16,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Image Ready',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: AppTheme.cardDecoration,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.info_outline,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Instructions for clear photo',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _buildInstructionItem(
                        'Keep eye wide open and avoid blinking'),
                    const SizedBox(height: 14),
                    _buildInstructionItem(
                        'Use a bright, indirect light source'),
                    const SizedBox(height: 14),
                    _buildInstructionItem(
                        'Position camera about 2-3 inches away'),
                    const SizedBox(height: 14),
                    _buildInstructionItem(
                        'Ensure the retina fills the circular guide'),
                    const SizedBox(height: 14),
                    _buildInstructionItem(
                        'Only TIF format images are accepted'),
                    const SizedBox(height: 14),
                    _buildInstructionItem(
                        'Image size must be 5 MB or smaller'),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _selectedImage != null && !_isAnalyzing
                      ? _startAnalysis
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _selectedImage != null
                        ? AppTheme.primaryColor
                        : Colors.grey[300],
                    disabledBackgroundColor: Colors.grey[300],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: _selectedImage != null ? 3 : 0,
                  ),
                  child: _isAnalyzing
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'Analyzing...',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: _selectedImage != null
                                  ? Colors.white
                                  : Colors.grey[600],
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Start AI Analysis',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: _selectedImage != null
                                    ? Colors.white
                                    : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (_isAnalyzing) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Analyzing your scan…',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'The AI server may take up to a minute to wake up '
                              'on the first scan. Please keep the app open.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Privacy secured & end-to-end encrypted',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildInstructionItem(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: AppTheme.primaryColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(
            Icons.check,
            color: Colors.white,
            size: 16,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textPrimary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
