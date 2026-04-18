import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

// NewsArticle model class
class HealthNewsArticle {
  final String title;
  final String snippet;
  final String link;
  final String sourceName;
  final String thumbnail;
  final String date;

  HealthNewsArticle({
    required this.title,
    required this.snippet,
    required this.link,
    required this.sourceName,
    required this.thumbnail,
    required this.date,
  });

  factory HealthNewsArticle.fromJson(Map<String, dynamic> json) {
    String sourceName = 'Unknown';
    if (json['source'] != null) {
      if (json['source'] is String) {
        sourceName = json['source'];
      } else if (json['source'] is Map<String, dynamic>) {
        sourceName = json['source']['name'] ?? json['source']['title'] ?? 'Unknown';
      }
    }

    String thumbnail = '';
    if (json['thumbnail'] != null) {
      if (json['thumbnail'] is String) {
        thumbnail = json['thumbnail'];
      } else if (json['thumbnail'] is Map<String, dynamic>) {
        thumbnail = json['thumbnail']['url'] ?? json['thumbnail']['src'] ?? json['thumbnail']['href'] ?? '';
      }
    }

    if (thumbnail.isEmpty) {
      thumbnail = json['image']?.toString() ?? json['urlToImage']?.toString() ?? json['imageUrl']?.toString() ?? json['img']?.toString() ?? '';
    }

    if (thumbnail.isEmpty && json['stories'] != null) {
      final stories = json['stories'] as List?;
      if (stories != null && stories.isNotEmpty) {
        final firstStory = stories[0] as Map<String, dynamic>?;
        if (firstStory?['thumbnail'] != null) {
          thumbnail = firstStory?['thumbnail']['url']?.toString() ?? firstStory?['thumbnail']['src']?.toString() ?? '';
        }
      }
    }

    String date = DateTime.now().toString();
    if (json['date'] != null && json['date'] is String) {
      date = json['date'];
    } else if (json['published_date'] != null && json['published_date'] is String) {
      date = json['published_date'];
    } else if (json['publishedAt'] != null && json['publishedAt'] is String) {
      date = json['publishedAt'];
    }

    return HealthNewsArticle(
      title: json['title']?.toString() ?? '',
      snippet: json['snippet']?.toString() ?? json['description']?.toString() ?? '',
      link: json['link']?.toString() ?? json['url']?.toString() ?? '',
      sourceName: sourceName,
      thumbnail: thumbnail,
      date: date,
    );
  }

  String getFallbackImageUrl() {
    final title = this.title.toLowerCase();
    final snippet = this.snippet.toLowerCase();
    final content = '$title $snippet';

    if (content.contains('ayushman') || content.contains('pmjay') || content.contains('health insurance') || content.contains('healthcare scheme')) {
      return 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=400&h=250&fit=crop';
    } else if (content.contains('vaccine') || content.contains('vaccination') || content.contains('immunization')) {
      return 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?w=400&h=250&fit=crop';
    } else if (content.contains('mental health') || content.contains('wellness') || content.contains('meditation') || content.contains('yoga')) {
      return 'https://images.unsplash.com/photo-1506126613408-eca07ce68773?w=400&h=250&fit=crop';
    } else if (content.contains('medicine') || content.contains('drug') || content.contains('pharmacy') || content.contains('treatment')) {
      return 'https://images.unsplash.com/photo-1471864190281-a93a3070b6de?w=400&h=250&fit=crop';
    } else if (content.contains('fitness') || content.contains('exercise') || content.contains('nutrition') || content.contains('diet')) {
      return 'https://images.unsplash.com/photo-1490645935967-10de6ba17061?w=400&h=250&fit=crop';
    } else if (content.contains('hospital') || content.contains('clinic') || content.contains('doctor') || content.contains('medical')) {
      return 'https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?w=400&h=250&fit=crop';
    } else {
      return 'https://images.unsplash.com/photo-1505751172876-fa1923c5c528?w=400&h=250&fit=crop';
    }
  }

  String getImageUrl() {
    if (thumbnail.isNotEmpty && _isValidImageUrl(thumbnail)) {
      return thumbnail;
    }
    return getFallbackImageUrl();
  }

  bool _isValidImageUrl(String url) {
    if (url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      return uri.scheme.startsWith('http') &&
          (url.toLowerCase().contains('.jpg') ||
              url.toLowerCase().contains('.jpeg') ||
              url.toLowerCase().contains('.png') ||
              url.toLowerCase().contains('.webp') ||
              url.contains('unsplash') ||
              url.contains('images'));
    } catch (e) {
      return false;
    }
  }

  String getFormattedDate() {
    try {
      final dateTime = DateTime.parse(date);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Recent';
    }
  }

  String getGoogleSearchUrl() {
    final searchQuery = Uri.encodeComponent(title);
    return 'https://www.google.com/search?q=$searchQuery';
  }

  void showLinkOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'How would you like to read this article?',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.open_in_new, color: Colors.blue),
              ),
              title: Text('Open Original Article', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
              subtitle: Text(link.isNotEmpty ? 'View on original website' : 'Link not available', style: GoogleFonts.poppins(fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                if (link.isNotEmpty) {
                  _copyToClipboard(context, link, 'Article link copied!');
                } else {
                  _copyToClipboard(context, getGoogleSearchUrl(), 'Google search link copied!');
                }
              },
              enabled: true,
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.search, color: Colors.red),
              ),
              title: Text('Search on Google', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
              subtitle: Text('Find this article on Google', style: GoogleFonts.poppins(fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                _copyToClipboard(context, getGoogleSearchUrl(), 'Google search link copied!');
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  static void _copyToClipboard(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        backgroundColor: const Color(0xFF2196F3),
      ),
    );
  }
}

// HealthNewsFilter model class
class HealthNewsFilter {
  final String name;
  final IconData icon;
  final Color color;
  final List<String> queries;

  HealthNewsFilter({
    required this.name,
    required this.icon,
    required this.color,
    required this.queries,
  });
}

class HealthNewsPage extends StatefulWidget {
  const HealthNewsPage({super.key});

  @override
  State<HealthNewsPage> createState() => _HealthNewsPageState();
}

class _HealthNewsPageState extends State<HealthNewsPage> with TickerProviderStateMixin {
  int _selectedIndex = 2;
  int _selectedFilterIndex = 0;
  List<HealthNewsArticle> _newsArticles = [];
  List<HealthNewsArticle> _filteredArticles = [];
  HealthNewsArticle? _featuredNews;
  bool _isLoading = true;
  String _error = '';

  late TabController _tabController;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  // SerpApi configuration
  static const String _apiKey = '539f6e6085b9479678ab9f8430016d84ea4a4bafb7c51328224ebc330c65a01f';
  static const String _baseUrl = 'https://serpapi.com/search.json';

  // Health and schemes filter categories
  final List<HealthNewsFilter> _filters = [
    HealthNewsFilter(
      name: 'All News',
      icon: Icons.medical_services,
      color: const Color(0xFF2196F3),
      queries: [
        'healthcare India',
        'health news India',
        'medical updates India'
      ],
    ),
    HealthNewsFilter(
      name: 'Government Schemes',
      icon: Icons.account_balance,
      color: Colors.blue,
      queries: [
        'Ayushman Bharat India',
        'PMJAY health insurance India',
        'Ayushman Bharat Yojana',
        'government health scheme India',
        'healthcare welfare India',
        'PM health insurance India',
      ],
    ),
    HealthNewsFilter(
      name: 'Hospitals & Clinics',
      icon: Icons.local_hospital,
      color: Colors.red,
      queries: [
        'hospital India',
        'healthcare facility India',
        'medical center India',
        'clinic services India',
      ],
    ),
    HealthNewsFilter(
      name: 'Medicines & Vaccines',
      icon: Icons.vaccines,
      color: Colors.green,
      queries: [
        'vaccine India',
        'vaccination program India',
        'medicine availability India',
        'drug prices India',
        'pharmacy India',
      ],
    ),
    HealthNewsFilter(
      name: 'Mental Health',
      icon: Icons.psychology,
      color: Colors.purple,
      queries: [
        'mental health India',
        'wellness programs India',
        'mental healthcare India',
        'psychological support India',
      ],
    ),
    HealthNewsFilter(
      name: 'Health Policies',
      icon: Icons.policy,
      color: Colors.indigo,
      queries: [
        'health policy India',
        'healthcare reform India',
        'medical regulations India',
        'health ministry India',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _filters.length, vsync: this);
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _animationController.forward();
    _loadHealthNews();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _triggerHaptic() {
    HapticFeedback.lightImpact();
  }

  Future<void> _loadHealthNews() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final articles = await _fetchNewsFromSerpApi();

      if (mounted) {
        setState(() {
          _newsArticles = articles;
          _filterArticles();
          if (articles.isNotEmpty) {
            _featuredNews = articles.first;
          }
          _isLoading = false;
        });

        if (_animationController.isCompleted ||
            _animationController.isDismissed) {
          _animationController.forward();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to load news: ${e.toString()}';
          _isLoading = false;
        });
      }
    }
  }

  void _filterArticles() {
    if (_selectedFilterIndex == 0) {
      _filteredArticles = List.from(_newsArticles);
    } else {
      _filteredArticles = _newsArticles.where((article) {
        return _getCategoryForArticle(article) ==
            _filters[_selectedFilterIndex].name;
      }).toList();

      if (_filteredArticles.isEmpty && _newsArticles.isNotEmpty) {
        _filteredArticles = _newsArticles.take(3).toList();
      }
    }
  }

  String _getCategoryForArticle(HealthNewsArticle article) {
    final title = article.title.toLowerCase();
    final snippet = article.snippet.toLowerCase();
    final content = '$title $snippet';

    if (content.contains('ayushman') || content.contains('pmjay') ||
        content.contains('health insurance') ||
        content.contains('government scheme') ||
        content.contains('welfare') || content.contains('yojana')) {
      return 'Government Schemes';
    } else if (content.contains('hospital') || content.contains('clinic') ||
        content.contains('medical center') ||
        content.contains('healthcare facility')) {
      return 'Hospitals & Clinics';
    } else if (content.contains('vaccine') || content.contains('medicine') ||
        content.contains('drug') || content.contains('pharmacy') ||
        content.contains('vaccination') || content.contains('immunization')) {
      return 'Medicines & Vaccines';
    } else
    if (content.contains('mental health') || content.contains('psychology') ||
        content.contains('wellness') || content.contains('counseling') ||
        content.contains('stress') || content.contains('anxiety')) {
      return 'Mental Health';
    } else if (content.contains('policy') || content.contains('regulation') ||
        content.contains('reform') || content.contains('ministry') ||
        content.contains('law') || content.contains('guidelines')) {
      return 'Health Policies';
    }
    return 'All News';
  }

  Future<List<HealthNewsArticle>> _fetchNewsFromSerpApi() async {
    try {
      final currentFilter = _filters[_selectedFilterIndex];
      final query = currentFilter.queries[DateTime
          .now()
          .millisecond % currentFilter.queries.length];

      final uri = Uri.parse(_baseUrl).replace(queryParameters: {
        'engine': 'google_news',
        'q': query,
        'gl': 'in',
        'hl': 'en',
        'api_key': _apiKey,
      });

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data is Map<String, dynamic>) {
          final newsResults = data['news_results'] as List?;

          if (newsResults != null && newsResults.isNotEmpty) {
            List<HealthNewsArticle> articles = [];

            for (var item in newsResults) {
              try {
                if (item is Map<String, dynamic>) {
                  articles.add(HealthNewsArticle.fromJson(item));
                }
              } catch (e) {
                continue;
              }
            }

            if (articles.isNotEmpty) {
              return articles;
            }
          }
        }

        return _getSampleArticles();
      }

      throw Exception('Failed to load news data: ${response.statusCode}');
    } catch (e) {
      return _getSampleArticles();
    }
  }

  List<HealthNewsArticle> _getSampleArticles() {
    return [
      HealthNewsArticle(
        title: 'Ayushman Bharat Scheme: Latest Updates and Benefits',
        snippet: 'Government announces expansion of Ayushman Bharat health insurance coverage for more families across India.',
        link: '',
        sourceName: 'Health Ministry',
        thumbnail: 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=400&h=250&fit=crop',
        date: DateTime.now().subtract(const Duration(hours: 2)).toString(),
      ),
      HealthNewsArticle(
        title: 'New Vaccination Drive Launched Nationwide',
        snippet: 'Free vaccination programs expanded to cover more diseases and age groups across the country.',
        link: '',
        sourceName: 'Health Watch',
        thumbnail: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?w=400&h=250&fit=crop',
        date: DateTime.now().subtract(const Duration(hours: 5)).toString(),
      ),
      HealthNewsArticle(
        title: 'Mental Health Awareness Program Reaches Rural Areas',
        snippet: 'New initiative focuses on bringing mental health support and counseling services to underserved communities.',
        link: '',
        sourceName: 'Wellness India',
        thumbnail: 'https://images.unsplash.com/photo-1506126613408-eca07ce68773?w=400&h=250&fit=crop',
        date: DateTime.now().subtract(const Duration(hours: 8)).toString(),
      ),
      HealthNewsArticle(
        title: 'Healthcare Infrastructure Development in Rural India',
        snippet: 'Government plans to establish new primary health centers and upgrade existing facilities in rural regions.',
        link: '',
        sourceName: 'Medical Times',
        thumbnail: 'https://images.unsplash.com/photo-1519494026892-80bbd2d6fd0d?w=400&h=250&fit=crop',
        date: DateTime.now().subtract(const Duration(days: 1)).toString(),
      ),
    ];
  }

  Future<void> _refreshNews() async {
    if (mounted) {
      _animationController.reset();
      await _loadHealthNews();
    }
  }

  void _onFilterChanged(int index) {
    if (_selectedFilterIndex != index) {
      setState(() {
        _selectedFilterIndex = index;
        _isLoading = true;
      });
      _triggerHaptic();
      if (mounted) {
        _animationController.reset();
        _loadHealthNews();
      }
    }
  }

  void _onItemTapped(int index) {
    _triggerHaptic();
    setState(() {
      _selectedIndex = index;
    });
  }

  Color _getCategoryColor(HealthNewsArticle article) {
    final category = _getCategoryForArticle(article);
    final filter = _filters.firstWhere(
          (f) => f.name == category,
      orElse: () => _filters[0],
    );
    return filter.color;
  }

  void _showArticleDetails(HealthNewsArticle article) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          DraggableScrollableSheet(
            initialChildSize: 0.8,
            maxChildSize: 0.95,
            minChildSize: 0.5,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 50,
                      height: 5,
                      margin: const EdgeInsets.only(top: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                height: 220,
                                width: double.infinity,
                                child: Image.network(
                                  article.getImageUrl(),
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child,
                                      loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      height: 220,
                                      color: Colors.grey[100],
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          value: loadingProgress
                                              .expectedTotalBytes != null
                                              ? loadingProgress
                                              .cumulativeBytesLoaded /
                                              loadingProgress
                                                  .expectedTotalBytes!
                                              : null,
                                          color: const Color(0xFF2196F3),
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      height: 220,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            _getCategoryColor(article)
                                                .withOpacity(0.3),
                                            _getCategoryColor(article)
                                                .withOpacity(0.1),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Center(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment
                                              .center,
                                          children: [
                                            Icon(Icons.medical_services,
                                                size: 50,
                                                color: _getCategoryColor(
                                                    article)),
                                            const SizedBox(height: 8),
                                            Text('Health News',
                                                style: GoogleFonts.poppins(
                                                    color: _getCategoryColor(
                                                        article),
                                                    fontWeight: FontWeight
                                                        .w500)),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              article.title,
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _getCategoryColor(article)
                                        .withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    article.sourceName,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: _getCategoryColor(article),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _getCategoryForArticle(article),
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  article.getFormattedDate(),
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Text(
                              article.snippet,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                color: Colors.black87,
                                height: 1.6,
                              ),
                            ),
                            const SizedBox(height: 32),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      _triggerHaptic();
                                      Navigator.pop(context);
                                      article.showLinkOptions(context);
                                    },
                                    icon: const Icon(Icons.open_in_new),
                                    label: const Text('Read Article'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _getCategoryColor(
                                          article),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: _getCategoryColor(article)),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: IconButton(
                                    onPressed: () {
                                      _triggerHaptic();
                                      Navigator.pop(context);
                                      HealthNewsArticle._copyToClipboard(
                                        context,
                                        article.getGoogleSearchUrl(),
                                        'Google search link copied!',
                                      );
                                    },
                                    icon: Icon(Icons.search,
                                        color: _getCategoryColor(article)),
                                    tooltip: 'Copy Google Search Link',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[200]!),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      color: Colors.grey[600], size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Tap "Read Article" to get link options, or use the search button to copy Google search link.',
                                      style: GoogleFonts.poppins(fontSize: 12,
                                          color: Colors.grey[600],
                                          height: 1.4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilterTabs(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshNews,
                color: const Color(0xFF2196F3),
                child: _buildContent(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24.0),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () {
                  _triggerHaptic();
                  Navigator.pop(context);
                },
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: const Icon(
                      Icons.arrow_back, color: Colors.white, size: 24),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                    Icons.medical_services, color: Colors.white, size: 28),
              ),
              GestureDetector(
                onTap: _refreshNews,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2196F3).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: const Icon(
                      Icons.refresh, color: Color(0xFF2196F3), size: 24),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Health News',
                  style: GoogleFonts.poppins(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Latest healthcare updates & schemes',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs() {
    return Container(
      height: 60,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _filters.length,
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = _selectedFilterIndex == index;

          return GestureDetector(
            onTap: () => _onFilterChanged(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                  colors: [filter.color, filter.color.withOpacity(0.7)],
                )
                    : null,
                color: isSelected ? null : Colors.white,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: isSelected ? filter.color : Colors.grey[300]!,
                  width: isSelected ? 0 : 1.5,
                ),
                boxShadow: isSelected
                    ? [
                  BoxShadow(
                    color: filter.color.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
                    : [],
              ),
              child: Row(
                children: [
                  Icon(
                    filter.icon,
                    color: isSelected ? Colors.white : filter.color,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    filter.name,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight
                          .w500,
                      color: isSelected ? Colors.white : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: const Color(0xFF2196F3)),
            const SizedBox(height: 16),
            Text(
              'Loading health news...',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      );
    }

    if (_error.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'Unable to load news',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _error,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _refreshNews,
                icon: const Icon(Icons.refresh),
                label: const Text('Try Again'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_filteredArticles.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.newspaper, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No articles found',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try selecting a different category',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      );
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _filteredArticles.length + (_featuredNews != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == 0 && _featuredNews != null &&
              _selectedFilterIndex == 0) {
            return _buildFeaturedCard(_featuredNews!);
          }

          final articleIndex = (_featuredNews != null &&
              _selectedFilterIndex == 0) ? index - 1 : index;
          final article = _filteredArticles[articleIndex];

          return _buildNewsCard(article);
        },
      ),
    );
  }

  Widget _buildFeaturedCard(HealthNewsArticle article) {
    return GestureDetector(
      onTap: () {
        _triggerHaptic();
        _showArticleDetails(article);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _getCategoryColor(article).withOpacity(0.2),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Container(
                height: 280,
                width: double.infinity,
                child: Image.network(
                  article.getImageUrl(),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _getCategoryColor(article),
                            _getCategoryColor(article).withOpacity(0.7),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(Icons.medical_services, size: 80,
                            color: Colors.white.withOpacity(0.5)),
                      ),
                    );
                  },
                ),
              ),
              Container(
                height: 280,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.8),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.star, color: Colors.amber, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        'Featured',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getCategoryColor(article),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _getCategoryForArticle(article),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        article.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            article.sourceName,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: const BoxDecoration(
                              color: Colors.white70,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            article.getFormattedDate(),
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNewsCard(HealthNewsArticle article) {
    return GestureDetector(
      onTap: () {
        _triggerHaptic();
        _showArticleDetails(article);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
              child: Container(
                width: 120,
                height: 120,
                child: Image.network(
                  article.getImageUrl(),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _getCategoryColor(article).withOpacity(0.3),
                            _getCategoryColor(article).withOpacity(0.1),
                          ],
                        ),
                      ),
                      child: Icon(
                        Icons.medical_services,
                        color: _getCategoryColor(article),
                        size: 40,
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getCategoryColor(article).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _getCategoryForArticle(article),
                        style: GoogleFonts.poppins(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: _getCategoryColor(article),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      article.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            article.sourceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                        Text(
                          article.getFormattedDate(),
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            color: Colors.black38,
                          ),
                        ),
                      ],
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

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_outlined, 'Home', 0),
              _buildNavItem(Icons.agriculture_outlined, 'Farm', 1),
              _buildNavItem(Icons.medical_services, 'Health', 2),
              _buildNavItem(Icons.person_outline, 'Profile', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2196F3).withOpacity(0.1) : Colors
              .transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? const Color(0xFF2196F3) : Colors.black54,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? const Color(0xFF2196F3) : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
