import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconly/iconly.dart';
import 'dart:ui' as ui;

class FullMarsiyaScreen extends StatefulWidget {
  const FullMarsiyaScreen({super.key});
  static const Color accentTeal = Color(0xFF0B3D2E);
  static const Color bgColor = Color(0xFFF2F7F7);
  @override
  State<FullMarsiyaScreen> createState() => _FullMarsiyaScreenState();
}

class _FullMarsiyaScreenState extends State<FullMarsiyaScreen>
    with SingleTickerProviderStateMixin {
  final String apiUrl =
      "https://marsiyaapp.site/api/get_full_marsiya_pdf.php?api_key=MOHAMMADASKERYMALIKFROMNOWLARI";
  bool _isLoading = true;
  bool _isError = false;
  String _errorMessage = '';
  List<dynamic> _pdfList = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    fetchPdfList();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text;
      });
    });
    _tabController = TabController(length: 2, vsync: this);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels < -100 && !_isRefreshing) {
      setState(() {
        _isRefreshing = true;
      });
      fetchPdfList().then((_) {
        setState(() {
          _isRefreshing = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> fetchPdfList() async {
    setState(() {
      _isLoading = true;
      _isError = false;
    });
    try {
      final response = await http.get(Uri.parse(apiUrl));
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        if (jsonData['status'] == 'success') {
          setState(() {
            _pdfList = jsonData['data'];
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
            _isError = true;
            _errorMessage = jsonData['message'] ?? 'Failed to load data';
          });
        }
      } else {
        setState(() {
          _isLoading = false;
          _isError = true;
          _errorMessage = 'Server error: ${response.statusCode}';
        });
      }
    } catch (e) {
      print("Error fetching PDFs: $e");
      setState(() {
        _isLoading = false;
        _isError = true;
        _errorMessage = 'Network error: $e';
      });
    }
  }

  // Filter the list based on the search query
  List<dynamic> get filteredPdfList {
    if (_searchQuery.isEmpty) return _pdfList;
    return _pdfList.where((item) {
      final title = item['title']?.toString().toLowerCase() ?? "";
      final author =
          (item['manual_author'] ?? item['author_name'] ?? "")
              .toString()
              .toLowerCase();
      return title.contains(_searchQuery.toLowerCase()) ||
          author.contains(_searchQuery.toLowerCase());
    }).toList();
  }

  // Return list sorted by uploaded_date in descending order
  List<dynamic> get recentlyUploadedPdfList {
    List<dynamic> list = List.from(filteredPdfList);
    list.sort((a, b) {
      DateTime dateA =
          DateTime.tryParse(a['uploaded_date'] ?? "") ?? DateTime(1970);
      DateTime dateB =
          DateTime.tryParse(b['uploaded_date'] ?? "") ?? DateTime(1970);
      return dateB.compareTo(dateA);
    });
    return list;
  }

  // Format the uploaded date string
  String formatDate(String dateStr) {
    try {
      DateTime dt = DateTime.parse(dateStr);
      return "${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}";
    } catch (e) {
      return dateStr;
    }
  }

  // Handle tap on a PDF item
  void _onItemTap(Map<String, dynamic> item) {
    if (item['pdf_url'] != null && item['pdf_url'].toString().isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (context) => PdfViewerScreen(
                pdfUrl: item['pdf_url'],
                title: item['title'] ?? 'PDF Viewer',
              ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF not available'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildSearchBar() {
    return Container(
      height: 40,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: GoogleFonts.poppins(
          color: Colors.grey.shade800,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Search by title or author...',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey.shade400,
            fontSize: 12,
          ),
          prefixIcon: Icon(
            IconlyLight.search,
            color: FullMarsiyaScreen.accentTeal.withOpacity(0.6),
            size: 18,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, color: Colors.grey.shade400, size: 16),
                  onPressed: () {
                    _searchController.clear();
                    setState(() { _searchQuery = ''; });
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: FullMarsiyaScreen.accentTeal.withOpacity(0.3),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  // A shimmer loading effect for list items
  Widget _buildShimmerLoading() {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 6,
        itemBuilder: (context, index) {
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.shade200,
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            FullMarsiyaScreen.accentTeal,
                            FullMarsiyaScreen.accentTeal.withOpacity(0.7),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    title: Container(
                      height: 20,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        Container(
                          height: 16,
                          width: 150,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 16,
                          width: 100,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMarsiyaItem(Map<String, dynamic> item) {
    String displayAuthor = "";
    if (item['manual_author'] != null && item['manual_author'].toString().isNotEmpty) {
      displayAuthor = item['manual_author'];
    } else if (item['author_id'] != null && item['author_id'].toString() == "1") {
      displayAuthor = item['author_name'] ?? "Askery";
    } else {
      displayAuthor = item['author_name'] ?? "Unknown";
    }

    String displayTitle = item['title']?.toString() ?? '';
    if (displayTitle.isEmpty) displayTitle = "Untitled Marsiya";

    String formattedDate = formatDate(item['uploaded_date'] ?? "");
    String views = item['views']?.toString() ?? "0";

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => _onItemTap(item),
            borderRadius: BorderRadius.circular(14),
            splashColor: FullMarsiyaScreen.accentTeal.withOpacity(0.08),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Hero(
                    tag: 'pdf_icon_${item['id'] ?? DateTime.now().toString()}',
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0B3D2E), Color(0xFF0A5C3C)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Center(
                        child: Icon(Icons.menu_book_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayTitle,
                          style: GoogleFonts.notoNastaliqUrdu(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            height: 1.7,
                            color: const Color(0xFF2D3A3A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: ui.TextDirection.rtl,
                          textAlign: TextAlign.right,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(IconlyLight.profile, size: 10, color: FullMarsiyaScreen.accentTeal.withOpacity(0.7)),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                displayAuthor != "null" ? displayAuthor : "Unknown",
                                style: GoogleFonts.poppins(
                                  color: FullMarsiyaScreen.accentTeal.withOpacity(0.8),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _buildInfoChip(IconlyLight.calendar, formattedDate, FullMarsiyaScreen.accentTeal),
                            const SizedBox(width: 6),
                            _buildInfoChip(IconlyLight.show, "$views", FullMarsiyaScreen.accentTeal),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    IconlyLight.arrow_right_2,
                    color: FullMarsiyaScreen.accentTeal.withOpacity(0.4),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 10, color: color.withOpacity(0.5)),
        const SizedBox(width: 2),
        Text(
          text,
          style: GoogleFonts.poppins(
            color: color.withOpacity(0.6),
            fontSize: 9,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(IconlyBold.danger, color: Colors.red.shade400, size: 80),
            const SizedBox(height: 16),
            Text(
              "Oops! Something went wrong",
              style: GoogleFonts.nunitoSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage,
              style: GoogleFonts.nunitoSans(
                color: Colors.grey.shade600,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: fetchPdfList,
              icon: const Icon(IconlyBold.arrow_right_circle),
              label: Text(
                "Try Again",
                style: GoogleFonts.nunitoSans(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: FullMarsiyaScreen.accentTeal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyListView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, color: Colors.grey.shade400, size: 80),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty
                ? "No matching results found"
                : "No PDFs available",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _searchQuery.isNotEmpty
                ? "Try adjusting your search criteria"
                : "Check back later for new content",
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          if (_searchQuery.isNotEmpty) const SizedBox(height: 24),
          if (_searchQuery.isNotEmpty)
            ElevatedButton.icon(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                });
              },
              icon: const Icon(Icons.clear),
              label: const Text("Clear Search"),
              style: ElevatedButton.styleFrom(
                backgroundColor: FullMarsiyaScreen.accentTeal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRefreshIndicator() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: _isRefreshing ? 80 : 0,
      child: Center(
        child:
            _isRefreshing
                ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          FullMarsiyaScreen.accentTeal,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      "Refreshing...",
                      style: TextStyle(
                        color: FullMarsiyaScreen.accentTeal,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                )
                : const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FullMarsiyaScreen.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Custom compact header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(IconlyLight.arrow_left_2, color: FullMarsiyaScreen.accentTeal, size: 18),
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'مکمل مرثیہ',
                          style: GoogleFonts.notoNastaliqUrdu(
                            color: FullMarsiyaScreen.accentTeal,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            height: 1.8,
                          ),
                          textDirection: ui.TextDirection.rtl,
                        ),
                        Text(
                          'Full Marsiya PDF',
                          style: GoogleFonts.poppins(
                            color: FullMarsiyaScreen.accentTeal.withOpacity(0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Search bar
            _buildSearchBar(),
            // Split pill tabs
            _buildPillTabs(),
            // Pull-to-refresh indicator
            _buildRefreshIndicator(),
            // Main content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // All PDFs tab
                  _isLoading
                      ? _buildShimmerLoading()
                      : _isError
                      ? _buildErrorView()
                      : filteredPdfList.isEmpty
                      ? _buildEmptyListView()
                      : RefreshIndicator(
                        onRefresh: fetchPdfList,
                        color: FullMarsiyaScreen.accentTeal,
                        child: AnimationLimiter(
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            itemCount: filteredPdfList.length,
                            itemBuilder: (context, index) {
                              final item = filteredPdfList[index];
                              return AnimationConfiguration.staggeredList(
                                position: index,
                                duration: const Duration(milliseconds: 500),
                                child: SlideAnimation(
                                  verticalOffset: 50.0,
                                  child: FadeInAnimation(child: _buildMarsiyaItem(item)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                  // Recently uploaded tab
                  _isLoading
                      ? _buildShimmerLoading()
                      : _isError
                      ? _buildErrorView()
                      : recentlyUploadedPdfList.isEmpty
                      ? _buildEmptyListView()
                      : RefreshIndicator(
                        onRefresh: fetchPdfList,
                        color: FullMarsiyaScreen.accentTeal,
                        child: AnimationLimiter(
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                            itemCount: recentlyUploadedPdfList.length,
                            itemBuilder: (context, index) {
                              final item = recentlyUploadedPdfList[index];
                              return AnimationConfiguration.staggeredList(
                                position: index,
                                duration: const Duration(milliseconds: 500),
                                child: SlideAnimation(
                                  verticalOffset: 50.0,
                                  child: FadeInAnimation(child: _buildMarsiyaItem(item)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillTabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      height: 34,
      child: Row(
        children: [
          _buildPillTab(0, 'All PDFs', Icons.menu_book_rounded),
          const SizedBox(width: 6),
          _buildPillTab(1, 'Recent', IconlyLight.time_circle),
        ],
      ),
    );
  }

  Widget _buildPillTab(int index, String title, IconData icon) {
    final isActive = _tabController.index == index;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _tabController.animateTo(index);
          setState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 34,
          decoration: BoxDecoration(
            color: isActive ? FullMarsiyaScreen.accentTeal : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive ? FullMarsiyaScreen.accentTeal : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: isActive ? Colors.white : Colors.grey.shade600),
              const SizedBox(width: 4),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive ? Colors.white : Colors.grey.shade600,
                  height: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PdfViewerScreen extends StatefulWidget {
  final String pdfUrl;
  final String title;

  const PdfViewerScreen({super.key, required this.pdfUrl, required this.title});

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late PDFViewController _pdfViewController;
  int _currentPage = 0;
  int _totalPages = 0;
  bool _isInitialized = false;
  bool _isLoading = true;
  String? _localPath;

  @override
  void initState() {
    super.initState();
    _loadPdf();

    // Show in-app notification when PDF is opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showInAppNotification();
    });
  }

  Future<void> _loadPdf() async {
    try {
      final response = await http.get(Uri.parse(widget.pdfUrl));
      final bytes = response.bodyBytes;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/document.pdf');
      await file.writeAsBytes(bytes);
      setState(() {
        _localPath = file.path;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading PDF: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showInAppNotification() {
    Fluttertoast.showToast(
      msg: "This PDF is available exclusively in this app",
      toastLength: Toast.LENGTH_LONG,
      gravity: ToastGravity.TOP,
      backgroundColor: FullMarsiyaScreen.accentTeal,
      textColor: Colors.white,
      fontSize: 16.0,
    );
  }

  void _sharePdf() {
    Share.share(
      'Check out this amazing Marsiya: ${widget.title}. Available exclusively in our app!',
      subject: 'Sharing Marsiya PDF: ${widget.title}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FullMarsiyaScreen.bgColor,
      body: SafeArea(
        child: Column(
          children: [
            // Custom compact header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(IconlyLight.arrow_left_2, color: FullMarsiyaScreen.accentTeal, size: 18),
                      padding: EdgeInsets.zero,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: GoogleFonts.notoNastaliqUrdu(
                        color: FullMarsiyaScreen.accentTeal,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        height: 1.8,
                      ),
                      overflow: TextOverflow.ellipsis,
                      textDirection: ui.TextDirection.rtl,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: Icon(IconlyBold.send, color: FullMarsiyaScreen.accentTeal, size: 16),
                      padding: EdgeInsets.zero,
                      onPressed: _sharePdf,
                      tooltip: 'Share',
                    ),
                  ),
                ],
              ),
            ),
            // PDF content
            Expanded(
              child: Stack(
                children: [
                  if (_isLoading)
                    const Center(
                      child: CircularProgressIndicator(color: FullMarsiyaScreen.accentTeal),
                    )
                  else if (_localPath != null)
                    PDFView(
                      filePath: _localPath!,
                      enableSwipe: true,
                      swipeHorizontal: false,
                      autoSpacing: true,
                      pageFling: true,
                      onRender: (pages) {
                        setState(() {
                          _totalPages = pages!;
                          _isInitialized = true;
                        });
                      },
                      onViewCreated: (PDFViewController controller) {
                        _pdfViewController = controller;
                      },
                      onPageChanged: (int? page, int? total) {
                        if (page != null) {
                          setState(() {
                            _currentPage = page + 1;
                          });
                        }
                      },
                    )
                  else
                    Center(
                      child: Text(
                        'Failed to load PDF',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  if (_isInitialized)
                    Positioned(
                      bottom: 16,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: FullMarsiyaScreen.accentTeal.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Page $_currentPage of $_totalPages',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
